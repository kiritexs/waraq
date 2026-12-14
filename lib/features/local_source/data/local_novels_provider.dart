// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Live view of the novels imported from the user's own `local/` folder.
//
// A plain Drift stream rather than a re-scan: the rows are the source of
// truth once imported, so the list updates the moment a scan writes —
// no refresh button, no stale count.

import 'package:drift/drift.dart' hide Column;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/database.dart';
import '../../../core/database/database_provider.dart';
import 'local_library_service.dart';

/// Novels imported from `local/`, alphabetical.
final localNovelsProvider = StreamProvider<List<NovelEntity>>((ref) {
  final db = ref.watch(databaseProvider);
  return (db.select(db.novels)
        ..where((t) => t.sourceId.equals(kLocalSourceId))
        ..orderBy([(t) => OrderingTerm.asc(t.title)]))
      .watch();
});

/// How much is in the local library — drives the Browse row's subtitle.
///
/// Chapters are counted with a grouped query rather than by loading
/// every row: a folder of a few hundred chapters is entirely normal.
typedef LocalLibrarySize = ({int novels, int chapters});

final localLibrarySizeProvider = StreamProvider<LocalLibrarySize>((ref) {
  final db = ref.watch(databaseProvider);
  final count = db.chapters.id.count();
  final query =
      db.selectOnly(db.chapters).join([
          innerJoin(db.novels, db.novels.id.equalsExp(db.chapters.novelId)),
        ])
        ..addColumns([count, db.novels.id])
        ..where(db.novels.sourceId.equals(kLocalSourceId))
        ..groupBy([db.novels.id]);

  return query.watch().map((rows) {
    var chapters = 0;
    for (final r in rows) {
      chapters += r.read(count) ?? 0;
    }
    return (novels: rows.length, chapters: chapters);
  });
});
