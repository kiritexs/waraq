// AsyncNotifier for Novel Details — Phase 4.3.
//
// Flow per build/refresh:
//   1. Read the `novels` row from DB by id (always exists — Source Detail
//      pre-created it via `NovelLookupService.findOrCreate`).
//   2. Call `PluginService.getNovelDetails(sourceId, url)`.
//   3. Persist returned metadata back to `novels` (author, description,
//      status, genres, cover URL). Chapters are upserted into `chapters`
//      by `(novelId, url)` so existing read/bookmark/scroll-position
//      flags are preserved (Drift Companion semantics — unset columns
//      stay untouched on update).
//   4. Re-read the now-fresh novel row + chapter list and emit.
//
// Error UX (per memory/feedback_error_ux.md — cache-aware degradation):
//   - First load fails → `AsyncError` with no cached data → screen
//     renders the inline `ErrorState`.
//   - Refresh fails when prior data exists → `AsyncError.copyWithPrevious`
//     preserves the last good state in `valueOrNull` → screen keeps
//     showing it + fires a snackbar with Retry.
//
// `inLibrary` toggle is intentionally NOT routed through this notifier
// — it has its own one-shot method (`setInLibrary`) that writes the
// flag and re-reads the row, so toggling never re-fetches from the
// plugin or rewrites chapters.

import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/database.dart';
import '../../../core/database/database_provider.dart';
import '../../../core/plugins/plugin_providers.dart';
import '../../../core/utils/logger.dart';

/// Aggregate state — the novel row plus its chapters (sorted by
/// `sourceOrder`). Records give value equality so Riverpod doesn't
/// rebuild consumers when the references are the same.
typedef NovelDetailsState = ({NovelEntity novel, List<ChapterEntity> chapters});

class NovelDetailsNotifier extends FamilyAsyncNotifier<NovelDetailsState, int> {
  AppDatabase get _db => ref.read(databaseProvider);

  @override
  Future<NovelDetailsState> build(int novelId) async {
    // TEMP instrumentation (remove once the freeze is diagnosed). Logs
    // how long each phase of a novel-detail load takes so we can see
    // whether the cost is the plugin fetch (worker), the persist (DB
    // writes on main), or the final reads — independent of guesswork.
    final sw = Stopwatch()..start();
    final novel = await _readNovel(novelId);
    final tRead = sw.elapsedMilliseconds;
    final service = await ref.read(pluginServiceProvider.future);
    final details = await service.getNovelDetails(novel.sourceId, novel.url);
    final tFetch = sw.elapsedMilliseconds;
    final chCount = (details['chapters'] as List?)?.length ?? 0;
    final descLen = (details['description'] as String?)?.length ?? 0;
    await _persist(novel, details);
    final tPersist = sw.elapsedMilliseconds;
    final refreshed = await _readNovel(novelId);
    final chapters = await _readChapters(novelId);
    sw.stop();
    log.d(
      '[novel-detail timing] ${novel.url}\n'
      '  readNovel:   ${tRead}ms\n'
      '  getDetails:  ${tFetch - tRead}ms  (chapters=$chCount, descLen=$descLen)\n'
      '  persist:     ${tPersist - tFetch}ms\n'
      '  finalReads:  ${sw.elapsedMilliseconds - tPersist}ms\n'
      '  TOTAL:       ${sw.elapsedMilliseconds}ms',
    );
    return (novel: refreshed, chapters: chapters);
  }

  /// Pull-to-refresh / retry. Same flow as `build` but preserves the
  /// previous state through the loading transition.
  Future<void> refresh() async {
    state = const AsyncLoading<NovelDetailsState>().copyWithPrevious(state);
    try {
      final s = await build(arg);
      state = AsyncData<NovelDetailsState>(s);
    } catch (e, st) {
      state = AsyncError<NovelDetailsState>(e, st).copyWithPrevious(state);
    }
  }

  /// Toggle "Add to library" — writes the flag, re-reads the row, emits
  /// a new state preserving the chapter list. Never triggers a plugin
  /// call.
  Future<void> setInLibrary(bool inLibrary) async {
    final current = state.valueOrNull;
    if (current == null) return;
    await (_db.update(_db.novels)..where((t) => t.id.equals(current.novel.id)))
        .write(NovelsCompanion(inLibrary: Value(inLibrary)));
    final refreshed = await _readNovel(current.novel.id);
    state = AsyncData<NovelDetailsState>((
      novel: refreshed,
      chapters: current.chapters,
    ));
  }

  /// Bulk-flip `chapters.isRead` across a set of chapter ids. Stamps
  /// `lastReadAt` to now when transitioning to read=true; clears it on
  /// read=false. Doesn't insert a `history_entries` row — manual
  /// marking from the chapter list isn't the same UX signal as
  /// actually opening a chapter via the Reader. Re-reads the chapter
  /// list afterwards so the UI reflects the change.
  Future<void> setChaptersRead(Iterable<int> chapterIds, bool isRead) async {
    final current = state.valueOrNull;
    if (current == null || chapterIds.isEmpty) return;
    final ids = chapterIds.toList(growable: false);
    await (_db.update(_db.chapters)..where((t) => t.id.isIn(ids))).write(
      ChaptersCompanion(
        isRead: Value(isRead),
        lastReadAt: isRead ? Value(DateTime.now()) : const Value(null),
        // Marking UNREAD also wipes reading progress — the partial
        // progress bar clears and a re-read starts from the top.
        // Marking read leaves scrollPosition untouched (absent).
        scrollPosition: isRead ? const Value.absent() : const Value(0),
      ),
    );
    final chapters = await _readChapters(current.novel.id);
    state = AsyncData<NovelDetailsState>((
      novel: current.novel,
      chapters: chapters,
    ));
  }

  /// Single-chapter shortcut around [setChaptersRead]. Convenience for
  /// callers that already have a scalar id (tests, single-row UIs).
  Future<void> setChapterRead(int chapterId, bool isRead) =>
      setChaptersRead({chapterId}, isRead);

  /// Bulk-flip `chapters.isBookmarked` across a set of chapter ids.
  Future<void> setChaptersBookmark(
    Iterable<int> chapterIds,
    bool isBookmarked,
  ) async {
    final current = state.valueOrNull;
    if (current == null || chapterIds.isEmpty) return;
    final ids = chapterIds.toList(growable: false);
    await (_db.update(_db.chapters)..where((t) => t.id.isIn(ids))).write(
      ChaptersCompanion(isBookmarked: Value(isBookmarked)),
    );
    final chapters = await _readChapters(current.novel.id);
    state = AsyncData<NovelDetailsState>((
      novel: current.novel,
      chapters: chapters,
    ));
  }

  /// Single-chapter shortcut around [setChaptersBookmark].
  Future<void> setChapterBookmark(int chapterId, bool isBookmarked) =>
      setChaptersBookmark({chapterId}, isBookmarked);

  /// Marks every chapter ordered before [chapterId] as read. Useful
  /// when a reader skips ahead and wants to clear the backlog. No-op
  /// when [chapterId] is the first chapter (no predecessors).
  ///
  /// Operates by `sourceOrder` — the natural ordering the source
  /// returns chapters in — so the menu works the same regardless of
  /// how the user sorts the list visually.
  Future<void> markPreviousChaptersRead(int chapterId) async {
    final current = state.valueOrNull;
    if (current == null) return;
    final pivot = current.chapters.firstWhere(
      (c) => c.id == chapterId,
      orElse: () => current.chapters.first,
    );
    final pivotOrder = pivot.sourceOrder;
    if (pivotOrder == null || pivotOrder <= 0) return;
    final now = DateTime.now();
    await (_db.update(_db.chapters)..where(
          (t) =>
              t.novelId.equals(current.novel.id) &
              t.sourceOrder.isSmallerThanValue(pivotOrder) &
              t.isRead.equals(false),
        ))
        .write(
          ChaptersCompanion(isRead: const Value(true), lastReadAt: Value(now)),
        );
    final chapters = await _readChapters(current.novel.id);
    state = AsyncData<NovelDetailsState>((
      novel: current.novel,
      chapters: chapters,
    ));
  }

  // ─── Internal helpers ───────────────────────────────────────────────

  Future<NovelEntity> _readNovel(int novelId) {
    return (_db.select(_db.novels)
          ..where((t) => t.id.equals(novelId))
          ..limit(1))
        .getSingle();
  }

  Future<List<ChapterEntity>> _readChapters(int novelId) {
    return (_db.select(_db.chapters)
          ..where((t) => t.novelId.equals(novelId))
          ..orderBy([(t) => OrderingTerm.asc(t.sourceOrder)]))
        .get();
  }

  Future<void> _persist(NovelEntity novel, Map<String, dynamic> details) async {
    // Update the novel row with full metadata. coverUrl can change
    // between the source listing (thumbnail) and the detail page
    // (full-size cover) — prefer the detail-page version when present.
    final author = details['author'] as String?;
    final description = details['description'] as String?;
    final status = details['status'] as String?;
    final coverUrl = (details['coverUrl'] as String?)?.isNotEmpty == true
        ? details['coverUrl'] as String
        : novel.coverUrl;
    final genresList = (details['genres'] as List?)?.cast<String>() ?? const [];

    // Inherit `language` from the source plugin's `language` column so
    // textDirectionForLanguage(...) can flip the Reader to RTL for
    // Arabic/Hebrew/Farsi/Urdu sources. Plugins can also override
    // explicitly via `details['language']` per-novel if needed.
    final detailsLang = details['language'] as String?;
    String? language = detailsLang ?? novel.language;
    if (language == null || language.isEmpty) {
      final pluginRow =
          await (_db.select(_db.plugins)
                ..where((t) => t.id.equals(novel.sourceId))
                ..limit(1))
              .getSingleOrNull();
      language = pluginRow?.language;
    }

    await (_db.update(_db.novels)..where((t) => t.id.equals(novel.id))).write(
      NovelsCompanion(
        author: Value(author),
        description: Value(description),
        status: Value(status),
        coverUrl: Value(coverUrl),
        genres: Value(jsonEncode(genresList)),
        language: Value(language),
        lastUpdateCheck: Value(DateTime.now()),
      ),
    );

    // Upsert chapters. The `chapters` table has an autoincrement `id`
    // primary key AND a unique key on `(novel_id, url)`. Drift's
    // `insertOnConflictUpdate` defaults to using the PK as the conflict
    // target, which doesn't catch the (novel_id, url) conflict on a
    // second visit — SQLite throws `UNIQUE constraint failed`. We use
    // `insert(..., onConflict: DoUpdate(target: [novelId, url]))` to
    // target the right key.
    //
    // The update Companion deliberately excludes `isRead`,
    // `isBookmarked`, `scrollPosition`, and `lastReadAt` so user-set
    // reading state is preserved for chapters that already exist.
    final chapters =
        (details['chapters'] as List?)?.cast<Map<String, dynamic>>() ??
        const [];
    // Batch ALL chapter upserts into a single transaction. Previously
    // this was a `for` loop of awaited `insert`s — each its own
    // implicit transaction (= one disk fsync per chapter on the main
    // isolate). For a novel with hundreds/thousands of chapters that's
    // hundreds of fsyncs blocking the UI. `batch()` runs them in one
    // transaction → one fsync → orders of magnitude faster.
    await _db.batch((b) {
      for (var i = 0; i < chapters.length; i++) {
        final c = chapters[i];
        final url = (c['url'] as String?) ?? '';
        final name = (c['name'] as String?) ?? '';
        final dateStr = c['dateUpload'] as String?;
        final date = (dateStr != null && dateStr.isNotEmpty)
            ? DateTime.tryParse(dateStr)
            : null;
        final number = c['chapterNumber'];
        final numberValue = number is num
            ? number.toDouble()
            : (number is String ? double.tryParse(number) : null);
        b.insert(
          _db.chapters,
          ChaptersCompanion.insert(
            novelId: novel.id,
            url: url,
            name: name,
            chapterNumber: Value(numberValue),
            dateUpload: Value(date),
            sourceOrder: Value(i),
          ),
          onConflict: DoUpdate(
            (old) => ChaptersCompanion(
              name: Value(name),
              chapterNumber: Value(numberValue),
              dateUpload: Value(date),
              sourceOrder: Value(i),
            ),
            target: [_db.chapters.novelId, _db.chapters.url],
          ),
        );
      }
    });
  }
}

final novelDetailsProvider =
    AsyncNotifierProvider.family<NovelDetailsNotifier, NovelDetailsState, int>(
      NovelDetailsNotifier.new,
    );

/// Live chapter list for a novel — a Drift **stream**, so read /
/// bookmark / scroll-position changes made anywhere (notably the
/// Reader marking a chapter read at 95 % scroll) reflect on the Novel
/// Details list immediately, with NO manual refresh.
///
/// The [NovelDetailsNotifier] still owns the header + the plugin
/// fetch/persist; this provider just mirrors the `chapters` table so
/// the list stays in sync with reading state. Ordered by `sourceOrder`
/// to match the notifier's one-shot read.
final novelChaptersProvider =
    StreamProvider.family<List<ChapterEntity>, int>((ref, novelId) {
      final db = ref.watch(databaseProvider);
      return (db.select(db.chapters)
            ..where((t) => t.novelId.equals(novelId))
            ..orderBy([(t) => OrderingTerm.asc(t.sourceOrder)]))
          .watch();
    });
