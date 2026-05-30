// AsyncNotifier for the Reader — Phase 3 MVP.
//
// Flow per build:
//   1. Read the chapter row from DB by id.
//   2. Read the owning novel row (need its `sourceId` for the plugin
//      invocation and `language` for `TextDirection` resolution).
//   3. Call `PluginService.getChapter(sourceId, chapter.url)`.
//   4. Normalize the result — the plugin contract (§20.4) returns
//      EITHER `{paragraphs: [...]}` OR `{text: '...'}`. We split `text`
//      on blank-line boundaries to produce paragraphs.
//   5. Emit the ReaderState.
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

import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:flutter/material.dart' show TextDirection;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/database.dart';
import '../../../core/database/database_provider.dart';
import '../../../core/plugins/plugin_providers.dart';

/// Aggregate state. `paragraphs` is the text body split for rendering;
/// keeping `chapter` + `novel` separate lets the screen read scroll
/// position, language, and chapter name without re-querying the DB.
///
/// `siblings` is every chapter in the novel ordered by `sourceOrder`
/// (then `id` as a stable tie-breaker) — used by the reader bottom
/// bar to compute prev/next + render the chapter-list sheet.
typedef ReaderState = ({
  NovelEntity novel,
  ChapterEntity chapter,
  List<String> paragraphs,
  List<ChapterEntity> siblings,
});

class ReaderNotifier extends FamilyAsyncNotifier<ReaderState, int> {
  AppDatabase get _db => ref.read(databaseProvider);

  // Set when the provider auto-disposes (reader popped / replaced).
  // Guards post-`await` `state =` (Riverpod 2.6 has no `ref.mounted` on
  // this notifier ref). No watched deps → onDispose means real disposal.
  bool _disposed = false;

  @override
  Future<ReaderState> build(int chapterId) async {
    ref.onDispose(() => _disposed = true);
    final chapter = await _readChapter(chapterId);
    final novel = await _readNovel(chapter.novelId);
    final siblings = await _readSiblings(novel.id);
    // Offline-first: if this chapter is DOWNLOADED, read its saved body
    // from disk instead of hitting the source. Falls through to a network
    // fetch only when it isn't downloaded (or the file is missing/corrupt).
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
      paragraphs: paragraphs,
      siblings: siblings,
    );
  }

  /// Pull-to-refresh / retry. Preserves previous text through the
  /// loading transition so the reader stays populated.
  Future<void> refresh() async {
    state = const AsyncLoading<ReaderState>().copyWithPrevious(state);
    try {
      final s = await build(arg);
      // Provider auto-disposes — bail if the reader popped mid-await.
      if (_disposed) return;
      state = AsyncData<ReaderState>(s);
    } catch (e, st) {
      if (_disposed) return;
      state = AsyncError<ReaderState>(e, st).copyWithPrevious(state);
    }
  }

  /// Records a "you opened this novel" event on the History feed.
  /// Called by the ReaderScreen once per mount.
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
  /// row — [recordOpen] already did that on mount.
  Future<void> markAsRead() async {
    final current = state.valueOrNull;
    if (current == null) return;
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
      paragraphs: current.paragraphs,
      siblings: current.siblings,
    ));
  }

  /// Persists the current scroll position as a 0..1 fraction of the
  /// chapter's full extent. Called on debounce / screen-pop. Safe to
  /// call with values outside [0, 1] — we clamp.
  Future<void> saveScrollFraction(double fraction) async {
    final current = state.valueOrNull;
    if (current == null) return;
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
  /// missing/corrupt — in which case we fall back to the source). The
  /// download service writes `jsonEncode(getChapter result)` to
  /// `downloads.localPath`, so decoding it yields the same shape the
  /// plugin returns (`{paragraphs: [...]}` / `{text: '...'}`).
  Future<Map<String, dynamic>?> _readDownloadedBody(int chapterId) async {
    final dl =
        await (_db.select(_db.downloads)
              ..where((t) => t.chapterId.equals(chapterId))
              ..limit(1))
            .getSingleOrNull();
    // 'done' == DownloadStatus.done.key (persisted as a plain string).
    if (dl == null || dl.status != 'done' || dl.localPath == null) return null;
    try {
      final file = File(dl.localPath!);
      if (!await file.exists()) return null;
      final decoded = jsonDecode(await file.readAsString());
      return decoded is Map<String, dynamic> ? decoded : null;
    } catch (_) {
      return null; // unreadable / corrupt → fall back to the source
    }
  }

  /// Normalizes the plugin's getChapter result into a list of paragraph
  /// strings. Per the contract (§20.4) the plugin returns ONE of:
  ///
  /// ```
  /// { paragraphs: ['...', '...'] }
  /// { text: 'Body with\n\nblank-line breaks.' }
  /// ```
  ///
  /// We accept both, strip empty entries, and trim whitespace.
  List<String> _paragraphsFromResult(Map<String, dynamic> raw) {
    final paragraphs = raw['paragraphs'];
    if (paragraphs is List) {
      return paragraphs
          .map((p) => p?.toString().trim() ?? '')
          .where((p) => p.isNotEmpty)
          .toList();
    }
    final text = raw['text'];
    if (text is String && text.isNotEmpty) {
      return text
          .split(RegExp(r'\n\s*\n'))
          .map((p) => p.trim())
          .where((p) => p.isNotEmpty)
          .toList();
    }
    return const <String>[];
  }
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
