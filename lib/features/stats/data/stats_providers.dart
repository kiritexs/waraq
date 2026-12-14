// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Library and reading statistics.
//
// Everything here is derived — no new columns, no denormalised counters
// to keep in sync. The numbers are computed from the rows that already
// exist, which means they can never drift out of date, and the cost is
// one grouped query per figure on a screen the user visits rarely.
//
// Scope: LIBRARY novels only for the library figures. A browse result
// the user looked at once is not part of "your library", and counting it
// would make the headline number meaningless.

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/database.dart';
import '../../../core/database/database_provider.dart';
import '../../downloads/data/storage_location_service.dart';
import '../../upcoming/data/upcoming_providers.dart';

/// Everything the Stats screen shows, in one snapshot.
typedef LibraryStats = ({
  int novels,
  int sources,
  int chapters,
  int chaptersRead,
  int finishedNovels,
  int downloadedChapters,
  Duration timeRead,
});

/// Bytes on disk. Kept OUT of [LibraryStats] and behind its own provider
/// because it is the only figure that needs a filesystem walk — folding
/// it in would make every recompute of the cheap counters pay for a
/// directory scan too.
final storageUsageProvider = FutureProvider<int>((ref) async {
  try {
    final store = await ref.watch(chapterStoreProvider.future);
    if (!store.isReady) return 0;
    return await store.usageBytes();
  } catch (_) {
    // No storage configured (or none available in tests) — report
    // nothing rather than failing the screen.
    return 0;
  }
});

const LibraryStats emptyLibraryStats = (
  novels: 0,
  sources: 0,
  chapters: 0,
  chaptersRead: 0,
  finishedNovels: 0,
  downloadedChapters: 0,
  timeRead: Duration.zero,
);

/// Recomputed whenever the underlying tables change, so the screen is
/// live rather than a snapshot taken on open.
final libraryStatsProvider = StreamProvider<LibraryStats>((ref) {
  final db = ref.watch(databaseProvider);

  // One stream over `novels` drives the recompute. Watching every table
  // separately and combining them would re-run the whole calculation
  // several times for a single logical change.
  return db
      .select(db.novels)
      .watch()
      .asyncMap((allNovels) => _compute(db, allNovels));
});

Future<LibraryStats> _compute(
  AppDatabase db,
  List<NovelEntity> allNovels,
) async {
  final library = allNovels.where((n) => n.inLibrary).toList();
  if (library.isEmpty) return emptyLibraryStats;

  final libraryIds = library.map((n) => n.id).toList();

  final chapterRows =
      await (db.selectOnly(db.chapters)
            ..addColumns([db.chapters.id, db.chapters.isRead])
            ..where(db.chapters.novelId.isIn(libraryIds)))
          .get();
  final chapters = chapterRows.length;
  final chaptersRead = chapterRows
      .where((r) => r.read(db.chapters.isRead) ?? false)
      .length;

  // Downloads are counted across the WHOLE table, not just library
  // novels: a download for a novel you removed from the library is
  // still occupying space, and this figure exists to answer "what is
  // taking up room".
  final downloadRows =
      await (db.selectOnly(db.downloads)
            ..addColumns([db.downloads.status])
            ..where(db.downloads.status.equals('done')))
          .get();

  final durationRows = await (db.selectOnly(
    db.historyEntries,
  )..addColumns([db.historyEntries.readingDurationMs])).get();
  var totalMs = 0;
  for (final r in durationRows) {
    totalMs += r.read(db.historyEntries.readingDurationMs) ?? 0;
  }

  return (
    novels: library.length,
    sources: library.map((n) => n.sourceId).toSet().length,
    chapters: chapters,
    chaptersRead: chaptersRead,
    finishedNovels: library.where((n) => isFinishedStatus(n.status)).length,
    downloadedChapters: downloadRows.length,
    timeRead: Duration(milliseconds: totalMs),
  );
}
