// AsyncNotifier for the Reader — Phase 3 MVP.
//
// Flow per build:
//   1. Read the chapter row from DB by id.
//   2. Read the owning novel row (need its `sourceId` for the plugin
//      invocation and `language` for `TextDirection` resolution).
//   3. Cheap check: is this chapter in the `downloadStatusesProvider`
//      map as `done`? If yes, decode the saved JSON file. If no (or
//      decode fails), call `PluginService.getChapter(...)`.
//   4. Normalize the result for rendering — the plugin contract (§20.4)
//      returns EITHER `{paragraphs: [...]}` OR `{text: '...'}`. We split
//      `text` on blank-line boundaries to produce paragraphs.
//   5. Emit the ReaderState carrying BOTH the raw plugin map and the
//      normalized paragraphs.
//
// Side effects exposed:
//   - `recordOpen()` upserts the History feed: deletes any prior
//     `history_entries` row for any chapter of this novel, then
//     inserts a fresh row pointing at the current chapter. Result:
//     History shows **one row per novel** with the most-recently-read
//     chapter — Mihon pattern. Called by the ReaderScreen once per
//     mount, independent of whether the user scrolls past 95 %.
//   - `markAsRead()` flips `chapters.isRead = true` and stamps
//     `lastReadAt`. Triggered when the screen scrolls past 95 %
//     (ARCHITECTURE.md §19.2). Doesn't touch `history_entries` —
//     `recordOpen` already handled that.
//   - `saveScrollFraction(double)` persists `chapters.scrollPosition`
//     as a 0.0..1.0 fraction so reopening the chapter restores the
//     scroll position. (Pixel-based v1; paragraph-index+offset
//     refinement specced in §19.2 deferred to a Reader polish pass.)
//   - `refresh()` ALWAYS fetches from the source, bypassing the
//     downloaded file. That's the only way for the user to pull an
//     updated translation when they have the chapter saved.

import 'dart:async';
import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart' show compute;
import 'package:flutter/material.dart' show TextDirection;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/database.dart';
import '../../../core/database/database_provider.dart';
import '../../../core/plugins/plugin_providers.dart';
import '../../../core/settings/app_settings_service.dart';
import '../../../core/utils/chapter_body.dart';
import '../../downloads/data/storage_location_service.dart';

/// Aggregate state.
///
/// - `paragraphs` — the text body split for rendering.
/// - `rawBody` — the original Map returned by `PluginService.getChapter`
///   (or read back from the on-disk download). Kept around so the
///   download service can reuse it when the user taps Download for a
///   chapter they just read, instead of re-fetching over the network.
///   Without this the cache path used to lose any non-paragraphs fields
///   the plugin produced (illustrations, footnotes, the original
///   `text` form, etc.).
/// - `chapter` / `novel` — kept separate so the screen can read scroll
///   position, language, and chapter name without re-querying the DB.
/// - `siblings` — every chapter in the novel ordered by `sourceOrder`
///   (then `id` as a stable tie-breaker), used by the reader bottom bar
///   to compute prev/next + render the chapter-list sheet.
typedef ReaderState = ({
  NovelEntity novel,
  ChapterEntity chapter,
  Map<String, dynamic> rawBody,
  List<String> paragraphs,
  List<RichParagraph> richParagraphs,
  List<ChapterEntity> siblings,
});

/// Bodies larger than this threshold are jsonDecoded off-thread via
/// `compute()`. For small bodies the isolate-spawn overhead dwarfs the
/// decode cost, so we inline the decode. 256 KB matches what a typical
/// long web-novel chapter weighs.
const int _kJsonDecodeOffThreadThreshold = 256 * 1024;

class ReaderNotifier extends FamilyAsyncNotifier<ReaderState, int> {
  AppDatabase get _db => ref.read(databaseProvider);

  // Set when the provider auto-disposes (reader popped / replaced).
  // Guards post-`await` `state =` (Riverpod 2.6 has no `ref.mounted` on
  // this notifier ref). No watched deps → onDispose means real disposal.
  bool _disposed = false;

  /// Incognito suppresses every write that would leave a trace of this
  /// reading session: the History row, the read flag, and the saved
  /// scroll position. Read fresh on each call rather than cached, so
  /// flipping the switch mid-session takes effect immediately — which
  /// is the behaviour someone reaching for incognito expects.
  Future<bool> _incognito() async {
    try {
      return await AppSettingsService(_db).getIncognitoMode();
    } catch (_) {
      // A settings read failing must never block reading; the safe
      // default is normal (non-incognito) behaviour, matching what the
      // user last saw in the UI.
      return false;
    }
  }

  /// In-flight guard for [refresh] — the cache-aware snackbar's Retry
  /// action, pull-to-refresh, and any future explicit-refresh affordance
  /// can otherwise race, firing two concurrent network fetches whose
  /// results clobber each other's state. Set true at the top of refresh,
  /// cleared in the finally.
  bool _refreshing = false;

  @override
  Future<ReaderState> build(int chapterId) async {
    ref.onDispose(() => _disposed = true);
    final chapter = await _readChapter(chapterId);
    final novel = await _readNovel(chapter.novelId);
    final siblings = await _readSiblings(novel.id);

    // Offline-first: if this chapter is downloaded AND the file decodes
    // cleanly, render from disk. Otherwise fall through to the plugin.
    final downloaded = await _readDownloadedBody(chapterId);
    final Map<String, dynamic> raw;
    if (downloaded != null) {
      raw = downloaded;
    } else {
      final service = await ref.read(pluginServiceProvider.future);
      raw = await service.getChapter(novel.sourceId, chapter.url);
    }
    final paragraphs = _paragraphsFromResult(raw);
    return (
      novel: novel,
      chapter: chapter,
      rawBody: raw,
      paragraphs: paragraphs,
      richParagraphs: richParagraphsFromChapterBody(raw),
      siblings: siblings,
    );
  }

  /// Pull-to-refresh / retry. Preserves previous text through the
  /// loading transition so the reader stays populated.
  ///
  /// Unlike [build], this ALWAYS fetches from the plugin — the offline
  /// shortcut is intentionally skipped so a user pulling-to-refresh on
  /// an already-downloaded chapter can grab an updated translation from
  /// the source. Without this, downloaded chapters are read-locked to
  /// their saved snapshot until the user removes the download.
  ///
  /// Guarded by [_refreshing] so two concurrent calls don't race two
  /// `getChapter` round-trips against each other.
  Future<void> refresh() async {
    if (_refreshing) return;
    _refreshing = true;
    state = const AsyncLoading<ReaderState>().copyWithPrevious(state);
    try {
      final chapter = await _readChapter(arg);
      final novel = await _readNovel(chapter.novelId);
      final siblings = await _readSiblings(novel.id);
      final service = await ref.read(pluginServiceProvider.future);
      final raw = await service.getChapter(novel.sourceId, chapter.url);
      final paragraphs = _paragraphsFromResult(raw);
      if (_disposed) return;
      state = AsyncData<ReaderState>((
        novel: novel,
        chapter: chapter,
        rawBody: raw,
        paragraphs: paragraphs,
        richParagraphs: richParagraphsFromChapterBody(raw),
        siblings: siblings,
      ));
    } catch (e, st) {
      if (_disposed) return;
      state = AsyncError<ReaderState>(e, st).copyWithPrevious(state);
    } finally {
      _refreshing = false;
    }
  }

  /// Records a "you opened this novel" event on the History feed.
  /// Called by the ReaderScreen once per mount. No-op in incognito.
  ///
  /// **Per-novel deduplication**: History shows one row per novel
  /// pointing at the **most-recently-opened chapter** (Mihon pattern).
  /// Each call atomically deletes any prior `history_entries` row
  /// belonging to a chapter of this novel, then inserts a fresh one
  /// for the current chapter. So re-reading chapter 5 of a novel after
  /// previously reading chapter 3 replaces the chapter-3 row instead
  /// of piling up.
  Future<void> recordOpen() async {
    final current = state.valueOrNull;
    if (current == null) return;
    if (await _incognito()) return;
    final novelId = current.novel.id;
    final newChapterId = current.chapter.id;
    final now = DateTime.now();

    await _db.transaction(() async {
      // Scope the delete by novel with a set-based subquery instead of
      // loading every chapter row just to collect ids (a real N+1 on
      // thousand-chapter novels). `customUpdate` with the `updates` set
      // keeps the history stream reactive.
      await _db.customUpdate(
        'DELETE FROM history_entries WHERE chapter_id IN '
        '(SELECT id FROM chapters WHERE novel_id = ?)',
        variables: [Variable.withInt(novelId)],
        updates: {_db.historyEntries},
      );
      await _db
          .into(_db.historyEntries)
          .insert(
            HistoryEntriesCompanion.insert(
              chapterId: newChapterId,
              readAt: now,
            ),
          );
    });
  }

  /// Marks the chapter as read and stamps `lastReadAt`. Triggered when
  /// the screen scrolls past 95% (§19.2). Doesn't insert a history
  /// row — [recordOpen] already did that on mount. No-op in incognito.
  Future<void> markAsRead() async {
    final current = state.valueOrNull;
    if (current == null) return;
    if (await _incognito()) return;
    final now = DateTime.now();
    await (_db.update(
      _db.chapters,
    )..where((t) => t.id.equals(current.chapter.id))).write(
      ChaptersCompanion(isRead: const Value(true), lastReadAt: Value(now)),
    );
    // Update local state so the UI reflects the new flag without
    // requiring a re-fetch from the plugin.
    final refreshed = await _readChapter(current.chapter.id);
    if (_disposed) return;
    state = AsyncData<ReaderState>((
      novel: current.novel,
      chapter: refreshed,
      rawBody: current.rawBody,
      paragraphs: current.paragraphs,
      richParagraphs: current.richParagraphs,
      siblings: current.siblings,
    ));
  }

  /// Persists the current scroll position as a 0..1 fraction of the
  /// chapter's full extent. Called on debounce / screen-pop. Safe to
  /// call with values outside [0, 1] — we clamp. No-op in incognito:
  /// resuming where you left off is exactly the trace incognito is
  /// meant not to leave.
  Future<void> saveScrollFraction(double fraction) async {
    final current = state.valueOrNull;
    if (current == null) return;
    if (await _incognito()) return;
    final clamped = fraction.isFinite ? fraction.clamp(0.0, 1.0) : 0.0;
    await (_db.update(_db.chapters)
          ..where((t) => t.id.equals(current.chapter.id)))
        .write(ChaptersCompanion(scrollPosition: Value(clamped)));
  }

  // ─── Internal helpers ───────────────────────────────────────────────

  Future<NovelEntity> _readNovel(int id) {
    return (_db.select(_db.novels)
          ..where((t) => t.id.equals(id))
          ..limit(1))
        .getSingle();
  }

  Future<ChapterEntity> _readChapter(int id) {
    return (_db.select(_db.chapters)
          ..where((t) => t.id.equals(id))
          ..limit(1))
        .getSingle();
  }

  /// All chapters in [novelId] ordered by `sourceOrder` (NULLs last
  /// via id tie-breaker). Used by the bottom-bar prev/next + the
  /// chapters list sheet.
  Future<List<ChapterEntity>> _readSiblings(int novelId) {
    final query = _db.select(_db.chapters)
      ..where((t) => t.novelId.equals(novelId))
      ..orderBy([
        (t) => OrderingTerm.asc(t.sourceOrder),
        (t) => OrderingTerm.asc(t.id),
      ]);
    return query.get();
  }

  /// Returns the saved body of a DOWNLOADED chapter, or null when it
  /// isn't downloaded (no `done` row, no `localPath`, or the file is
  /// missing/corrupt — in which case we fall back to the source).
  ///
  /// The downloads table is indexed on `chapter_id` (schema v3 +) so the
  /// SELECT is sub-ms even for users with zero downloads. We previously
  /// short-circuited via `downloadStatusesProvider` to avoid the DB
  /// hit entirely, but that pulled the DownloadService streaming chain
  /// into the reader-notifier dependency tree and hung widget tests
  /// where the reader provider was being settled.
  ///
  /// The file is jsonDecoded inline for typical-size bodies; bodies
  /// over [_kJsonDecodeOffThreadThreshold] are decoded via `compute()`
  /// so a 5 MB chapter won't block the UI thread during open.
  Future<Map<String, dynamic>?> _readDownloadedBody(int chapterId) async {
    final dl =
        await (_db.select(_db.downloads)
              ..where((t) => t.chapterId.equals(chapterId))
              ..limit(1))
            .getSingleOrNull();
    // 'done' literal must match `DownloadStatus.done.key`. We don't
    // import the enum here to keep the reader → downloads dep direction
    // one-way (downloads depends on reader for cache reuse, not the
    // reverse). A maintenance-time rename of the enum key needs to
    // update this string too — guarded by the download_service tests
    // round-tripping the same constant.
    if (dl == null || dl.status != 'done' || dl.localPath == null) return null;
    try {
      // Read through the store: `localPath` is a filesystem path on
      // desktop/iOS but a SAF `content://` URI on Android, which `dart:io`
      // cannot open at all.
      final store = await ref.read(chapterStoreProvider.future);
      final content = await store.readChapter(dl.localPath!);
      if (content == null || content.isEmpty) {
        // The row says `done` but the file is gone — the user deleted it
        // from a file manager, or the folder moved. Forget the row so the
        // chapter stops claiming to be downloaded, can be re-downloaded
        // (the queue skips `done` rows), and shows the right icon. Doing
        // it here means the app self-corrects AS YOU READ rather than
        // only on an explicit reindex.
        await _forgetMissingDownload(chapterId);
        return null;
      }
      // Downloads are stored as READABLE PROSE (paragraphs separated by a
      // blank line), not the raw plugin envelope. Handing it back as
      // `{text: ...}` runs it through the very same normalizer a live
      // fetch goes through, so a downloaded chapter renders identically to
      // a streamed one. Legacy downloads from before the storage rework
      // still hold JSON, so those are decoded on the old path first.
      if (content.trimLeft().startsWith('{')) {
        try {
          final decoded = content.length > _kJsonDecodeOffThreadThreshold
              ? await compute(jsonDecode, content)
              : jsonDecode(content);
          if (decoded is Map<String, dynamic>) return decoded;
        } catch (_) {
          // Not actually JSON — fall through and treat it as prose.
        }
      }
      return {'text': content};
    } catch (_) {
      return null; // unreadable / corrupt → fall back to the source
    }
  }

  /// Deletes a `done` download row whose file has vanished.
  ///
  /// Written directly rather than through `DownloadService` to keep the
  /// reader -> downloads dependency one-way (downloads depends on the
  /// reader for cache reuse, not the reverse). Guarded on `done` so an
  /// in-flight download is never cancelled by a read.
  Future<void> _forgetMissingDownload(int chapterId) async {
    try {
      await (_db.delete(_db.downloads)..where(
            (t) => t.chapterId.equals(chapterId) & t.status.equals('done'),
          ))
          .go();
    } catch (_) {
      // Self-healing is a nicety; never let it fail opening a chapter.
    }
  }

  /// Normalizes the plugin's getChapter result into paragraphs.
  /// Delegates to the shared implementation so the reader, the
  /// downloader and the export can never disagree about the text.
  List<String> _paragraphsFromResult(Map<String, dynamic> raw) =>
      paragraphsFromChapterBody(raw);
}

/// NOT autoDispose — a chapter's fetched text is cached in memory so
/// reopening it (or going prev/next and back) doesn't re-download from
/// the source every time. The reader route is keyed by chapterId so
/// prev/next still remounts the screen; only the cached fetch is reused.
final readerProvider =
    AsyncNotifierProvider.family<ReaderNotifier, ReaderState, int>(
      ReaderNotifier.new,
    );

/// Pure helper — resolves [TextDirection] from a BCP-47 language tag.
/// Public so tests and other features can reuse the same mapping.
TextDirection textDirectionForLanguage(String? language) {
  switch (language?.toLowerCase()) {
    case 'ar':
    case 'fa':
    case 'he':
    case 'ur':
      return TextDirection.rtl;
    default:
      return TextDirection.ltr;
  }
}
