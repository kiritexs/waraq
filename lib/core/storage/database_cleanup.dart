// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Removing novels the user only ever looked at.
//
// WHY THE DATABASE GROWS AT ALL
// -----------------------------
// Opening a novel from Browse pre-saves it (`NovelLookupService`) and,
// once its details load, persists EVERY chapter — that is what makes the
// chapter list, reading progress and downloads work without a second
// fetch. Nothing ever removes those rows: leaving the library sets
// `inLibrary = false`, and a novel that was never added has nothing to
// leave.
//
// So a year of browsing leaves thousands of chapter rows for novels the
// user never kept, and every query that joins chapters — the unread
// badge, the Updates feed, Statistics — pays for them on every write.
//
// WHAT IT REFUSES TO DELETE
// -------------------------
// Mihon's equivalent offers a "keep read entries" toggle. This is
// deliberately more conservative than a toggle: anything the user has
// touched is kept, always, with no option to lose it.
//
//   read chapters      reading history the library entry doesn't carry
//   history entries    the same, from the other direction
//   downloads          the ROWS would cascade away and the FILES would
//                      not, and the next storage reindex re-imports an
//                      orphaned folder through its `index.json` — as a
//                      library novel. Deleting these would resurrect
//                      them, worse than before.
//
// What is left is exactly the novels that were opened once and never
// returned to, which is the whole point.

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../database/database.dart';
import '../database/database_provider.dart';

typedef CleanupPreview = ({int novels, int chapters});

class DatabaseCleanupService {
  const DatabaseCleanupService(this._db);

  final AppDatabase _db;

  /// Ids of novels that are safe to remove. Shared by the preview and
  /// the delete so the number the user is shown is the number that goes.
  Future<List<int>> _removableIds() async {
    final rows = await _db
        .customSelect(
          '''
          SELECT n.id AS id FROM novels n
          WHERE n.in_library = 0
            AND NOT EXISTS (
              SELECT 1 FROM chapters c
              WHERE c.novel_id = n.id AND c.is_read = 1
            )
            AND NOT EXISTS (
              SELECT 1 FROM chapters c
              JOIN downloads d ON d.chapter_id = c.id
              WHERE c.novel_id = n.id
            )
            AND NOT EXISTS (
              SELECT 1 FROM chapters c
              JOIN history_entries h ON h.chapter_id = c.id
              WHERE c.novel_id = n.id
            )
          ''',
          readsFrom: {
            _db.novels,
            _db.chapters,
            _db.downloads,
            _db.historyEntries,
          },
        )
        .get();
    return [for (final r in rows) r.read<int>('id')];
  }

  /// What a cleanup would remove, without removing it.
  ///
  /// Chapters are counted too because they are the number that actually
  /// explains the database's size — a novel row is tiny, a thousand
  /// chapter rows are not.
  Future<CleanupPreview> preview() async {
    final ids = await _removableIds();
    if (ids.isEmpty) return (novels: 0, chapters: 0);
    final count = _db.chapters.id.count();
    final query = _db.selectOnly(_db.chapters)
      ..addColumns([count])
      ..where(_db.chapters.novelId.isIn(ids));
    final row = await query.getSingleOrNull();
    return (novels: ids.length, chapters: row?.read(count) ?? 0);
  }

  /// Removes them. Returns what went.
  ///
  /// One transaction: a half-finished cleanup would leave chapters whose
  /// novel is gone, which nothing in the app expects to find.
  Future<CleanupPreview> run() async {
    final summary = await preview();
    if (summary.novels == 0) return summary;
    final ids = await _removableIds();
    await _db.transaction(() async {
      // Chapters, history and downloads go with them by cascade — see
      // the foreign keys on those tables. `PRAGMA foreign_keys = ON`
      // runs in `beforeOpen` on every connection, which is what makes
      // that true rather than merely intended.
      await (_db.delete(_db.novels)..where((t) => t.id.isIn(ids))).go();
    });
    return summary;
  }
}

final databaseCleanupProvider = Provider<DatabaseCleanupService>(
  (ref) => DatabaseCleanupService(ref.watch(databaseProvider)),
);
