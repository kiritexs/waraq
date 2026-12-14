// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Providers backing the Migrate flow.
//
// - [migrateSourceCountsProvider] : how many LIBRARY novels each source
//   owns, so the Migrate sub-tab can badge sources and grey out empties.
// - [migrateSourceNovelsProvider] : the library novels for one source,
//   listed for multi-select on the source screen.
//
// Match previews (searching the target source for each title) run
// imperatively in the run screen's controller — see migrate_run_screen.dart.

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/database.dart';
import '../../../core/database/database_provider.dart';

/// `sourceId → count of in-library novels`. Live (Drift stream) so badges
/// update as novels are added / migrated away.
final migrateSourceCountsProvider = StreamProvider<Map<String, int>>((ref) {
  final db = ref.watch(databaseProvider);
  final count = db.novels.id.count();
  final query = db.selectOnly(db.novels)
    ..addColumns([db.novels.sourceId, count])
    ..where(db.novels.inLibrary.equals(true))
    ..groupBy([db.novels.sourceId]);
  return query.watch().map((rows) {
    return {
      for (final r in rows)
        (r.read(db.novels.sourceId) ?? ''): (r.read(count) ?? 0),
    };
  });
});

/// In-library novels for a single source, ordered by title. Streamed so
/// the multi-select list stays in sync if the library changes underneath.
final migrateSourceNovelsProvider = StreamProvider.autoDispose
    .family<List<NovelEntity>, String>((ref, pluginId) {
      final db = ref.watch(databaseProvider);
      return (db.select(db.novels)
            ..where(
              (t) => t.inLibrary.equals(true) & t.sourceId.equals(pluginId),
            )
            ..orderBy([(t) => OrderingTerm.asc(t.title)]))
          .watch();
    });

/// One-shot read of specific novels by id — used by the run screen, whose
/// target ids arrive via router `extra`.
final migrateNovelsByIdsProvider = FutureProvider.autoDispose
    .family<List<NovelEntity>, List<int>>((ref, ids) {
      final db = ref.watch(databaseProvider);
      return (db.select(db.novels)..where((t) => t.id.isIn(ids))).get();
    });

/// Payload handed from the source-selection screen to the run screen via
/// router `extra` — which novels to move and where to.
class MigrateRequest {
  const MigrateRequest({
    required this.sourcePluginId,
    required this.targetPluginId,
    required this.novelIds,
  });

  final String sourcePluginId;
  final String targetPluginId;
  final List<int> novelIds;

  /// Migrating within one source: the site moved its pages, and each novel
  /// is found again under its new address.
  bool get isSameSource => sourcePluginId == targetPluginId;
}

/// The search results [novelUrl] may be migrated to. Mihon's one rule: a
/// result that IS the novel (same source and same URL) is not a target —
/// on a same-source migration a title search usually finds the novel
/// itself first.
List<T>
migrationCandidates<T extends ({String url, String title, String? coverUrl})>(
  List<T> results, {
  required MigrateRequest request,
  required String novelUrl,
}) => [
  for (final r in results)
    if (r.url.isNotEmpty && !(request.isSameSource && r.url == novelUrl)) r,
];
