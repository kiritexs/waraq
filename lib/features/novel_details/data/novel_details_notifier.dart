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

/// Aggregate state — the novel row plus its chapters (sorted by
/// `sourceOrder`). Records give value equality so Riverpod doesn't
/// rebuild consumers when the references are the same.
typedef NovelDetailsState = ({NovelEntity novel, List<ChapterEntity> chapters});

class NovelDetailsNotifier extends FamilyAsyncNotifier<NovelDetailsState, int> {
  AppDatabase get _db => ref.read(databaseProvider);

  @override
  Future<NovelDetailsState> build(int novelId) async {
    final novel = await _readNovel(novelId);
    final service = await ref.read(pluginServiceProvider.future);
    final details = await service.getNovelDetails(novel.sourceId, novel.url);
    await _persist(novel, details);
    final refreshed = await _readNovel(novelId);
    final chapters = await _readChapters(novelId);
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

    await (_db.update(_db.novels)..where((t) => t.id.equals(novel.id))).write(
      NovelsCompanion(
        author: Value(author),
        description: Value(description),
        status: Value(status),
        coverUrl: Value(coverUrl),
        genres: Value(jsonEncode(genresList)),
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
      await _db
          .into(_db.chapters)
          .insert(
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
  }
}

final novelDetailsProvider =
    AsyncNotifierProvider.family<NovelDetailsNotifier, NovelDetailsState, int>(
      NovelDetailsNotifier.new,
    );
