// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// AsyncNotifier for the Reader — Phase 3 MVP.
//
// Flow per build:
//   1. Read the chapter row from DB by id.
//   2. Read the owning novel row (need its `sourceId` for the plugin
//      invocation and `language` for `TextDirection` resolution).
//   3. Cheap check: is this chapter in the `downloadStatusesProvider`
//      map as `done`? If yes, decode the saved JSON file. If no (or
//      decode fails), call `PluginService.getChapter(...)`.
//   4. Normalize the result for rendering — the plugin contract
//      returns EITHER `{paragraphs: [...]}` OR `{text: '...'}`. We split
//      `text` on blank-line boundaries to produce paragraphs.
//   5. Emit the ReaderState carrying BOTH the raw plugin map and the
//      normalized paragraphs.
//
// Side effects exposed:
//   - `recordOpen()` upserts the History feed: one row per CHAPTER,
//     moved to now if that chapter already has one. The FEED still
//     shows one row per novel — its most recent chapter, the Mihon
//     shape — but that reduction happens in the query, so the earlier
//     chapters survive for History's "remove just this one" to fall
//     back to. Called by the ReaderScreen once per mount, independent
//     of whether the user scrolls past 95 %.
//   - `markAsRead()` flips `chapters.isRead = true` and stamps
//     `lastReadAt`. Triggered when the screen scrolls past 95 %.
//     Doesn't touch `history_entries` — `recordOpen` already handled that.
//   - `reloadSiblings()` re-reads the novel's chapter list, so prev /
//     next and "N / M" follow chapters that arrived after the open.
//   - `toggleBookmark()` flips `chapters.isBookmarked`.
//   - `refresh()` ALWAYS fetches from the source, bypassing the
//     downloaded file. The Reader only OFFERS it when the chapter is
//     not downloaded, because the result is not written back to the
//     saved file — so on a downloaded chapter it would show text that
//     silently reverts on the next open.

import 'dart:async';
import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart' show compute;
import 'package:material_ui/material_ui.dart' show TextDirection;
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
  List<ChapterBlock> blocks,
  List<ChapterEntity> siblings,

  /// Whether the text on screen came from the downloaded file rather
  /// than the source. Reported by the state itself instead of read from
  /// `downloadStatusesProvider` for two reasons: it describes what was
  /// ACTUALLY rendered (a `done` row whose file has vanished self-heals
  /// and falls through to the source, and would otherwise be reported as
  /// offline), and watching that Drift stream from the reader keeps it
  /// alive for the screen's whole lifetime, which leaves widget tests
  /// with no stable point for `pumpAndSettle` — the same trap the
  /// reader-preset snapshot documents.
  bool fromDownload,
});

/// Credits [elapsed] to [chapterId]'s NEWEST history entry.
///
/// Lives here, rather than inline in the screen's dispose path, so it can
/// be tested — the caller runs from `dispose()` after five seconds of
/// reading, which a widget test cannot reasonably stage.
///
/// Targets ONE row on purpose. One entry per chapter is the intended
/// invariant but nothing enforces it: `MigrationService` repoints entries
/// onto the matched chapter unconditionally, so a novel read on two
/// sources can end up with two rows for one chapter. A bare
/// `WHERE chapter_id = ?` would then count the same session twice in the
/// library's time-read total.
Future<void> addReadingDuration(
  AppDatabase db,
  int chapterId,
  Duration elapsed,
) async {
  await db.customUpdate(
    'UPDATE history_entries SET reading_duration_ms = '
    'COALESCE(reading_duration_ms, 0) + ? WHERE id = ('
    'SELECT id FROM history_entries WHERE chapter_id = ? '
    'ORDER BY read_at DESC, id DESC LIMIT 1)',
    variables: [
      Variable.withInt(elapsed.inMilliseconds),
      Variable.withInt(chapterId),
    ],
    updates: {db.historyEntries},
  );
}

/// Bodies larger than this threshold are jsonDecoded off-thread via
/// `compute()`. For small bodies the isolate-spawn overhead dwarfs the
/// decode cost, so we inline the decode. 256 KB matches what a typical
/// long web-novel chapter weighs.
const int _kJsonDecodeOffThreadThreshold = 256 * 1024;

/// How many chapters stay in memory once their reader has closed,
/// counting the one on screen: it and the two before it.
///
/// Enough that prev/next and back are instant, and a hard ceiling. Each
/// entry holds the chapter text several times over plus the novel's whole
/// chapter list — about a megabyte for a 3,000-chapter novel — and with
/// no ceiling, reading through a long novel grew memory with every
/// chapter for the rest of the session.
const int kReaderChaptersKept = 3;

/// The keep-alive links for the most recently loaded chapters, oldest
/// first. Per container, so tests and the background engine each get
/// their own.
class _ReaderKeepAlive {
  final Map<int, KeepAliveLink> _links = {};

  void keep(int chapterId, KeepAliveLink link) {
    _links.remove(chapterId)?.close();
    _links[chapterId] = link;
    while (_links.length > kReaderChaptersKept) {
      _links.remove(_links.keys.first)!.close();
    }
  }

  void forget(int chapterId, KeepAliveLink link) {
    if (identical(_links[chapterId], link)) _links.remove(chapterId);
  }
}

final _readerKeepAliveProvider = Provider<_ReaderKeepAlive>(
  (ref) => _ReaderKeepAlive(),
);

class ReaderNotifier extends AutoDisposeFamilyAsyncNotifier<ReaderState, int> {
  AppDatabase get _db => ref.read(databaseProvider);

  /// Moves on every time this notifier's state is torn down. An async
  /// method captures it before its first await and drops its result if it
  /// has moved since, because the state it would write belongs to a build
  /// that no longer exists. (Riverpod 2.6 has no `ref.mounted` here.)
  ///
  /// A counter, not a `disposed` flag: `ref.invalidate` runs `onDispose`
  /// and then calls [build] again ON THIS SAME INSTANCE — the element
  /// keeps its notifier across rebuilds. A flag set there stayed set, so
  /// after the first invalidate every Retry, refresh and mark-as-read
  /// threw its own result away, and Retry left the reader loading forever.
  int _generation = 0;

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

  /// In-flight guard for [refresh] — the cache-aware toast's Retry
  /// action, pull-to-refresh, and any future explicit-refresh affordance
  /// can otherwise race, firing two concurrent network fetches whose
  /// results clobber each other's state. Set true at the top of refresh,
  /// cleared in the finally.
  bool _refreshing = false;

  @override
  Future<ReaderState> build(int chapterId) async {
    // Kept from the START of the load, so a reader closed mid-load still
    // finishes and caches it, and dropped again if the load fails:
    // reopening a chapter that errored should try again, not replay the
    // error from memory.
    final link = ref.keepAlive();
    final kept = ref.read(_readerKeepAliveProvider)..keep(chapterId, link);
    ref.onDispose(() {
      _generation++;
      kept.forget(chapterId, link);
    });
    try {
      return await _load(chapterId);
    } catch (_) {
      kept.forget(chapterId, link);
      link.close();
      rethrow;
    }
  }

  Future<ReaderState> _load(int chapterId) async {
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
      blocks: chapterBlocksFromChapterBody(raw),
      siblings: siblings,
      fromDownload: downloaded != null,
    );
  }

  /// Pull-to-refresh / retry. Preserves previous text through the
  /// loading transition so the reader stays populated.
  ///
  /// Unlike [build], this ALWAYS fetches from the plugin, skipping the
  /// offline shortcut. It does NOT write the result back to the saved
  /// file, so on a downloaded chapter the fresh text lasts only as long
  /// as the screen — which is why the Reader offers neither the refresh
  /// action nor pull-to-refresh while rendering from disk. Updating a
  /// saved chapter means removing the download and fetching it again.
  ///
  /// Guarded by [_refreshing] so two concurrent calls don't race two
  /// `getChapter` round-trips against each other.
  Future<void> refresh() async {
    if (_refreshing) return;
    _refreshing = true;
    final generation = _generation;
    state = const AsyncLoading<ReaderState>().copyWithPrevious(state);
    try {
      final chapter = await _readChapter(arg);
      final novel = await _readNovel(chapter.novelId);
      final siblings = await _readSiblings(novel.id);
      final service = await ref.read(pluginServiceProvider.future);
      final raw = await service.getChapter(novel.sourceId, chapter.url);
      final paragraphs = _paragraphsFromResult(raw);
      if (generation != _generation) return;
      state = AsyncData<ReaderState>((
        novel: novel,
        chapter: chapter,
        rawBody: raw,
        paragraphs: paragraphs,
        blocks: chapterBlocksFromChapterBody(raw),
        siblings: siblings,
        // refresh() deliberately bypasses the saved file, so whatever is
        // on screen afterwards came from the source.
        fromDownload: false,
      ));
    } catch (e, st) {
      if (generation != _generation) return;
      state = AsyncError<ReaderState>(e, st).copyWithPrevious(state);
    } finally {
      _refreshing = false;
    }
  }

  /// Records a "you opened this novel" event on the History feed.
  /// Called by the ReaderScreen once per mount. No-op in incognito.
  ///
  /// **One entry per chapter**, deduplicated by chapter: re-opening a
  /// chapter moves its existing entry to now rather than adding another.
  /// The History FEED still shows one row per novel — the most recently
  /// opened chapter, Mihon's shape — but that digest is computed by the
  /// query in `history_providers.dart` rather than by deleting the
  /// novel's other chapters here. Keeping them is what lets the feed
  /// offer "remove just this chapter" and fall back to the one read
  /// before it.
  Future<void> recordOpen() async {
    final current = state.valueOrNull;
    if (current == null) return;
    if (await _incognito()) return;
    final newChapterId = current.chapter.id;
    final now = DateTime.now();

    // One row per CHAPTER, not per novel. Earlier versions deleted every
    // entry for the novel first, which kept the table tiny but made the
    // history a single fact ("the last thing you read here") — there was
    // nothing behind the newest entry, so removing it could only drop
    // the novel out of the feed. Keeping the chapters is what lets the
    // History feed offer "remove this chapter" and fall back to the one
    // before it. The feed still shows one row per novel; that digest is
    // produced by the query in `history_providers.dart`.
    await _db.transaction(() async {
      // Re-reading a chapter moves its entry to now rather than adding a
      // second one, so the feed can't fill up with the same chapter.
      final existing =
          await (_db.select(_db.historyEntries)
                ..where((t) => t.chapterId.equals(newChapterId))
                ..limit(1))
              .getSingleOrNull();
      if (existing != null) {
        await (_db.update(_db.historyEntries)
              ..where((t) => t.id.equals(existing.id)))
            .write(HistoryEntriesCompanion(readAt: Value(now)));
      } else {
        await _db
            .into(_db.historyEntries)
            .insert(
              HistoryEntriesCompanion.insert(
                chapterId: newChapterId,
                readAt: now,
              ),
            );
      }
    });
  }

  /// Marks the chapter as read and stamps `lastReadAt`. Triggered when
  /// the screen scrolls past 95%. Doesn't insert a history
  /// row — [recordOpen] already did that on mount. No-op in incognito.
  Future<void> markAsRead() async {
    final current = state.valueOrNull;
    if (current == null) return;
    final generation = _generation;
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
    if (generation != _generation) return;
    state = AsyncData<ReaderState>((
      novel: current.novel,
      chapter: refreshed,
      rawBody: current.rawBody,
      paragraphs: current.paragraphs,
      blocks: current.blocks,
      siblings: current.siblings,
      // Only the read flag changed — the body on screen is the same one,
      // from wherever it came.
      fromDownload: current.fromDownload,
    ));
  }

  /// Re-reads the novel's chapter list into the state.
  ///
  /// The list is read once, when the chapter loads, and the loaded state
  /// is kept for a while (see [kReaderChaptersKept]). Chapters that
  /// arrive afterwards — a library update, a refresh on Novel Details —
  /// were invisible to the reader: Next stayed disabled on what had been
  /// the last chapter, and "N / M" kept the old M. The screen calls this
  /// when it opens, when the app comes back to the foreground and before
  /// the chapter list is shown, rather than watching the table: a live
  /// stream here keeps the reader from ever settling in widget tests (see
  /// `ReaderState.fromDownload`).
  Future<void> reloadSiblings() async {
    final current = state.valueOrNull;
    if (current == null) return;
    final generation = _generation;
    final siblings = await _readSiblings(current.novel.id);
    if (generation != _generation) return;
    final now = state.valueOrNull;
    if (now == null || _sameChapters(now.siblings, siblings)) return;
    state = AsyncData<ReaderState>((
      novel: now.novel,
      chapter: now.chapter,
      rawBody: now.rawBody,
      paragraphs: now.paragraphs,
      blocks: now.blocks,
      siblings: siblings,
      fromDownload: now.fromDownload,
    ));
  }

  /// Flips the chapter's bookmark. Allowed in incognito: a bookmark is
  /// something the user asked for, not a trace the app leaves behind.
  Future<void> toggleBookmark() async {
    final current = state.valueOrNull;
    if (current == null) return;
    final generation = _generation;
    await (_db.update(
      _db.chapters,
    )..where((t) => t.id.equals(current.chapter.id))).write(
      ChaptersCompanion(isBookmarked: Value(!current.chapter.isBookmarked)),
    );
    final refreshed = await _readChapter(current.chapter.id);
    if (generation != _generation) return;
    final now = state.valueOrNull ?? current;
    state = AsyncData<ReaderState>((
      novel: now.novel,
      chapter: refreshed,
      rawBody: now.rawBody,
      paragraphs: now.paragraphs,
      blocks: now.blocks,
      siblings: now.siblings,
      fromDownload: now.fromDownload,
    ));
  }

  /// Same chapters, same order, same read flags — what the bottom bar and
  /// the chapter list draw from.
  static bool _sameChapters(List<ChapterEntity> a, List<ChapterEntity> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i].id != b[i].id || a[i].isRead != b[i].isRead) return false;
    }
    return true;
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

/// autoDispose, with the last [kReaderChaptersKept] chapters held in
/// memory by keep-alive links: reopening one of those, or going prev/next
/// and back, reuses the fetched text instead of downloading it again. The
/// reader route is keyed by chapterId, so prev/next still remounts the
/// screen; only the cached fetch is reused.
final readerProvider = AsyncNotifierProvider.autoDispose
    .family<ReaderNotifier, ReaderState, int>(ReaderNotifier.new);

/// Pure helper — resolves [TextDirection] from a BCP-47 language tag.
/// Public so tests and other features can reuse the same mapping.
///
/// Reads the PRIMARY subtag: `ar-SA`, `ar_EG` and `fa-IR` are as
/// right-to-left as `ar` and `fa`, and matching the whole tag rendered
/// them left-to-right.
TextDirection textDirectionForLanguage(String? language) {
  final primary = (language ?? '').toLowerCase().split(RegExp('[-_]')).first;
  switch (primary) {
    case 'ar':
    case 'fa':
    case 'he':
    case 'ur':
      return TextDirection.rtl;
    default:
      return TextDirection.ltr;
  }
}

// LETTERS only, on both sides: the Arabic blocks also hold digits
// (٠-٩), punctuation (، ؟) and harakat, none of which says anything
// about which way a line runs.
final RegExp _rtlLetter = RegExp(r'(?=[֐-ࣿיִ-﷿ﹰ-﻿])\p{L}', unicode: true);
final RegExp _otherLetter = RegExp(r'(?![֐-ࣿיִ-﷿ﹰ-﻿])\p{L}', unicode: true);

/// Arabic harakat: tanween, fatha, damma, kasra, shadda, sukun and the
/// rarer marks after them (U+064B–U+065F), plus the dagger alif (U+0670).
final RegExp _harakat = RegExp('[ً-ٰٟ]');

/// [text] without its Arabic harakat — the reader's "hide harakat"
/// setting. Letters, digits and punctuation are untouched, so nothing
/// but the marks changes.
String stripHarakat(String text) => text.replaceAll(_harakat, '');

/// The direction one paragraph should run in, inside a novel that runs
/// in [novel].
///
/// A paragraph takes the novel's direction unless it has NO letters of
/// that direction at all. So an Arabic novel's "[Level Up!]" or an
/// all-English line runs left-to-right, and an all-Arabic line in an
/// English novel runs right-to-left — while an Arabic sentence that
/// merely STARTS with a Latin name keeps the novel's direction. The
/// browser's `dir=auto` (first strong character) gets that last case
/// wrong, and in machine-translated Arabic novels it is the common one.
TextDirection paragraphDirection(String text, TextDirection novel) {
  final hasRtl = _rtlLetter.hasMatch(text);
  final hasLtr = _otherLetter.hasMatch(text);
  if (novel == TextDirection.rtl) {
    return !hasRtl && hasLtr ? TextDirection.ltr : TextDirection.rtl;
  }
  return !hasLtr && hasRtl ? TextDirection.rtl : TextDirection.ltr;
}
