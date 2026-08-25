// MigrationService — moves a library novel from one source to another,
// transferring reading state (read flags, bookmarks, scroll positions,
// history, downloads, categories). Implements ARCHITECTURE.md §21.3.
//
// Each novel migrates inside its OWN transaction: the target details are
// fetched from the network FIRST (the slow, failable part), then a single
// atomic transaction re-keys everything. On any DB error the transaction
// rolls back and the novel is reported as failed — the old row is left
// untouched so nothing is lost.
//
// The old novel row is NOT deleted — it's flipped to `inLibrary = false`
// so the record (and any orphaned reading state on chapters the target
// lacks) survives for a possible manual re-import, matching §21.3 step 6.

import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/chapter_repository.dart';
import '../../../core/database/database.dart';
import '../../../core/database/database_provider.dart';
import '../../../core/plugins/plugin_providers.dart';
import '../../../core/plugins/plugin_service.dart';

/// Outcome of migrating one novel — drives the summary screen.
class MigrationOutcome {
  const MigrationOutcome({
    required this.sourceNovelId,
    required this.title,
    required this.success,
    this.newNovelId,
    this.error,
  });

  final int sourceNovelId;
  final String title;
  final bool success;
  final int? newNovelId;
  final String? error;
}

class MigrationService {
  MigrationService(this._db, this._service);

  final AppDatabase _db;
  final PluginService _service;

  /// Migrates [source] onto [targetPluginId] at [targetUrl]. [targetTitle]
  /// / [targetCoverUrl] seed the new row when the source's detail call
  /// doesn't return them. Returns a per-novel [MigrationOutcome]; never
  /// throws (failures are captured in the outcome).
  Future<MigrationOutcome> migrate({
    required NovelEntity source,
    required String targetPluginId,
    required String targetUrl,
    required String targetTitle,
    String? targetCoverUrl,
  }) async {
    // 1. Fetch target details OUTSIDE the transaction — network round-trip
    //    that can hang/fail; we don't want to hold a write lock across it.
    final Map<String, dynamic> details;
    try {
      details = await _service.getNovelDetails(targetPluginId, targetUrl);
    } catch (e) {
      return MigrationOutcome(
        sourceNovelId: source.id,
        title: source.title,
        success: false,
        error: 'Could not load the target novel: $e',
      );
    }

    // 2. Re-key everything atomically.
    try {
      final newId = await _db.transaction(
        () => _apply(
          source: source,
          targetPluginId: targetPluginId,
          targetUrl: targetUrl,
          targetTitle: targetTitle,
          targetCoverUrl: targetCoverUrl,
          details: details,
        ),
      );
      return MigrationOutcome(
        sourceNovelId: source.id,
        title: source.title,
        success: true,
        newNovelId: newId,
      );
    } catch (e) {
      return MigrationOutcome(
        sourceNovelId: source.id,
        title: source.title,
        success: false,
        error: '$e',
      );
    }
  }

  /// The transactional body. Returns the new (target) novel id.
  Future<int> _apply({
    required NovelEntity source,
    required String targetPluginId,
    required String targetUrl,
    required String targetTitle,
    required String? targetCoverUrl,
    required Map<String, dynamic> details,
  }) async {
    final now = DateTime.now();

    // ── a. Find-or-create the target novel row by (sourceId, url). A
    //    pre-existing row is the "duplicate on target" case (§21.4) — we
    //    merge the reading state into it rather than creating a second.
    final existing =
        await (_db.select(_db.novels)
              ..where(
                (t) =>
                    t.sourceId.equals(targetPluginId) & t.url.equals(targetUrl),
              )
              ..limit(1))
            .getSingleOrNull();
    final int newId =
        existing?.id ??
        await _db
            .into(_db.novels)
            .insert(
              NovelsCompanion.insert(
                sourceId: targetPluginId,
                url: targetUrl,
                title: targetTitle,
              ),
            );
    final mergingIntoSelf = newId == source.id; // pathological; guard anyway

    // ── b. Write target metadata + copy the library-meaningful fields from
    //    the old novel so the migrated row keeps its "added" history.
    final detailsTitle = (details['title'] as String?)?.isNotEmpty == true
        ? details['title'] as String
        : targetTitle;
    final coverUrl = (details['coverUrl'] as String?)?.isNotEmpty == true
        ? details['coverUrl'] as String
        : (targetCoverUrl ?? source.coverUrl);
    final genresList = (details['genres'] as List?)?.cast<String>() ?? const [];
    String? language = (details['language'] as String?) ?? source.language;
    if (language == null || language.isEmpty) {
      final pluginRow =
          await (_db.select(_db.plugins)
                ..where((t) => t.id.equals(targetPluginId))
                ..limit(1))
              .getSingleOrNull();
      language = pluginRow?.language;
    }

    await (_db.update(_db.novels)..where((t) => t.id.equals(newId))).write(
      NovelsCompanion(
        title: Value(detailsTitle),
        author: Value(details['author'] as String?),
        artist: Value(details['artist'] as String?),
        description: Value(details['description'] as String?),
        status: Value(details['status'] as String?),
        coverUrl: Value(coverUrl),
        genres: Value(jsonEncode(genresList)),
        language: Value(language),
        inLibrary: const Value(true),
        dateAdded: Value(source.dateAdded ?? now),
        dateAddedToLibrary: Value(source.dateAddedToLibrary ?? now),
        lastUpdateCheck: Value(now),
      ),
    );

    // ── c. Populate the target's chapter list (shared upsert — preserves
    //    any reading state already on a pre-existing target row).
    final rawChapters =
        (details['chapters'] as List?)?.cast<Map<String, dynamic>>() ??
        const [];
    await upsertChapters(_db, newId, rawChapters, novelTitle: detailsTitle);

    // ── d. Load both chapter lists and match them.
    final oldChapters = await (_db.select(
      _db.chapters,
    )..where((t) => t.novelId.equals(source.id))).get();
    final newChapters = await (_db.select(
      _db.chapters,
    )..where((t) => t.novelId.equals(newId))).get();
    final matches = _matchChapters(oldChapters, newChapters);

    // ── e/f. Copy reading state + move history / downloads onto the match.
    for (final old in oldChapters) {
      final match = matches[old.id];
      if (match == null || match.id == old.id) continue;

      await (_db.update(
        _db.chapters,
      )..where((t) => t.id.equals(match.id))).write(
        ChaptersCompanion(
          // OR-merge so a pre-existing target row that was already read
          // doesn't lose that when the old row was unread.
          isRead: Value(old.isRead || match.isRead),
          isBookmarked: Value(old.isBookmarked || match.isBookmarked),
          // Only overwrite progress when the old chapter actually had
          // some — otherwise keep whatever the target row had.
          scrollPosition: old.scrollPosition > 0.0
              ? Value(old.scrollPosition)
              : const Value.absent(),
          lastReadAt: old.lastReadAt != null
              ? Value(old.lastReadAt)
              : const Value.absent(),
        ),
      );

      // History: repoint every entry from the old chapter to the new one.
      await (_db.update(_db.historyEntries)
            ..where((t) => t.chapterId.equals(old.id)))
          .write(HistoryEntriesCompanion(chapterId: Value(match.id)));

      // Downloads: `chapterId` is UNIQUE, so only move when the target
      // chapter has none (otherwise leave the old row — its file stays on
      // the old, now-unlibraried novel). The .txt path stays valid on move.
      final targetHasDownload =
          await (_db.select(_db.downloads)
                ..where((t) => t.chapterId.equals(match.id))
                ..limit(1))
              .getSingleOrNull();
      if (targetHasDownload == null) {
        await (_db.update(_db.downloads)
              ..where((t) => t.chapterId.equals(old.id)))
            .write(DownloadsCompanion(chapterId: Value(match.id)));
      }
    }

    // Resume pointer: map the old "last read chapter" onto its match.
    final oldLastRead = source.lastReadChapterId;
    if (oldLastRead != null && matches[oldLastRead] != null) {
      await (_db.update(_db.novels)..where((t) => t.id.equals(newId))).write(
        NovelsCompanion(lastReadChapterId: Value(matches[oldLastRead]!.id)),
      );
    }

    if (mergingIntoSelf) return newId;

    // ── g. Re-link library categories (insert-or-ignore onto the new id,
    //    then drop the old links).
    final cats = await (_db.select(
      _db.novelCategories,
    )..where((t) => t.novelId.equals(source.id))).get();
    for (final cat in cats) {
      await _db
          .into(_db.novelCategories)
          .insert(
            NovelCategoriesCompanion.insert(
              novelId: newId,
              categoryId: cat.categoryId,
            ),
            mode: InsertMode.insertOrIgnore,
          );
    }
    await (_db.delete(
      _db.novelCategories,
    )..where((t) => t.novelId.equals(source.id))).go();

    // ── h. Retire the old novel from the library (kept for undo).
    await (_db.update(_db.novels)..where((t) => t.id.equals(source.id))).write(
      const NovelsCompanion(inLibrary: Value(false)),
    );

    return newId;
  }

  /// Maps each old chapter id → the best-matching new [ChapterEntity].
  /// Primary key: exact `chapterNumber`. Fallback: nearest number within
  /// ±0.5 (handles decimal/interlude chapters). Last resort: exact
  /// case-insensitive `name`. Unmatched chapters are simply absent.
  ///
  /// The mapping is **injective** — each target chapter is claimed by at
  /// most one old chapter. Without this, two old chapters near the same
  /// target (e.g. "7" and "7.4" both within ±0.5 of "7") would both map to
  /// it: the second's reading-state write would clobber the first's, and
  /// its downloaded file would be stranded (the move is skipped once the
  /// target already has one).
  Map<int, ChapterEntity> _matchChapters(
    List<ChapterEntity> oldChapters,
    List<ChapterEntity> newChapters,
  ) {
    final byNumber = <double, ChapterEntity>{};
    final byName = <String, ChapterEntity>{};
    final numbered = <ChapterEntity>[];
    for (final c in newChapters) {
      final n = c.chapterNumber;
      if (n != null) {
        byNumber.putIfAbsent(n, () => c);
        numbered.add(c);
      }
      byName.putIfAbsent(c.name.trim().toLowerCase(), () => c);
    }

    // Assign in priority order across ALL old chapters — exact number first,
    // then nearest ±0.5, then exact name — so a nearest-match from one old
    // chapter can't steal a target another matches exactly. Each target is
    // claimed at most once (injective).
    final result = <int, ChapterEntity>{};
    final used = <int>{};

    // Pass 1 — exact chapterNumber.
    for (final o in oldChapters) {
      final n = o.chapterNumber;
      if (n == null) continue;
      final exact = byNumber[n];
      if (exact != null && !used.contains(exact.id)) {
        result[o.id] = exact;
        used.add(exact.id);
      }
    }
    // Pass 2 — nearest chapterNumber within ±0.5.
    for (final o in oldChapters) {
      if (result.containsKey(o.id)) continue;
      final n = o.chapterNumber;
      if (n == null) continue;
      ChapterEntity? best;
      double bestDiff = 0.5 + 1e-9;
      for (final c in numbered) {
        if (used.contains(c.id)) continue;
        final diff = (c.chapterNumber! - n).abs();
        if (diff <= 0.5 && diff < bestDiff) {
          bestDiff = diff;
          best = c;
        }
      }
      if (best != null) {
        result[o.id] = best;
        used.add(best.id);
      }
    }
    // Pass 3 — exact (case-insensitive) name.
    for (final o in oldChapters) {
      if (result.containsKey(o.id)) continue;
      final named = byName[o.name.trim().toLowerCase()];
      if (named != null && !used.contains(named.id)) {
        result[o.id] = named;
        used.add(named.id);
      }
    }
    return result;
  }
}

final migrationServiceProvider = FutureProvider<MigrationService>((ref) async {
  final db = ref.watch(databaseProvider);
  final service = await ref.watch(pluginServiceProvider.future);
  return MigrationService(db, service);
});
