// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Riverpod providers for the Library tab.
//
// Streams `novels` rows where `inLibrary = true` (alphabetical by
// title; UI applies the user's chosen sort + filters on top). Drift's
// `watch()` auto-updates the stream when the underlying table
// changes, so toggling "Add to library" on Novel Details propagates
// to Library without an explicit refresh.
//
// Sibling providers stream per-novel chapter counts (unread,
// downloaded) for the card badges. Each is a single grouped query so
// the badge layer doesn't make N round-trips for N library novels.

import 'dart:async';

import 'package:drift/drift.dart' hide Column;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/covers/cover_storage_service.dart';
import '../../../core/database/database.dart';
import '../../../core/database/database_provider.dart';
import '../../../core/utils/logger.dart';

final libraryNovelsProvider = StreamProvider<List<NovelEntity>>((ref) {
  final db = ref.watch(databaseProvider);
  return (db.select(db.novels)
        ..where((t) => t.inLibrary.equals(true))
        ..orderBy([(t) => OrderingTerm.asc(t.title)]))
      .watch();
});

/// Batch removes novels from the library. Toggles `inLibrary = false`
/// but does NOT delete the rows — preserves reading state in case the
/// user re-adds. Used by the Library multi-select Remove action.
/// Also drops the locally-saved cover files (a re-add re-downloads
/// them) — best-effort, the flag write never fails on cover IO.
final removeFromLibraryProvider = Provider<Future<void> Function(Set<int>)>((
  ref,
) {
  final db = ref.watch(databaseProvider);
  return (Set<int> ids) async {
    if (ids.isEmpty) return;
    await (db.update(db.novels)..where((t) => t.id.isIn(ids))).write(
      const NovelsCompanion(inLibrary: Value(false)),
    );
    try {
      final covers = await ref.read(coverStorageProvider.future);
      for (final id in ids) {
        await covers.removeCover(id);
      }
    } catch (_) {
      // Cover persistence unavailable (tests) — nothing to clean up.
    }
  };
});

/// Undo for [removeFromLibraryProvider]: puts [ids] back exactly as they
/// were. Only the flag — `dateAddedToLibrary` was never touched by the
/// removal, and re-stamping it (as a fresh add does) would restart the
/// Updates feed for these novels. The removal deleted their saved covers,
/// so those are fetched again, best effort: a cover is always
/// re-downloadable, and the grid shows the network image meanwhile.
final restoreToLibraryProvider = Provider<Future<void> Function(Set<int>)>((
  ref,
) {
  final db = ref.watch(databaseProvider);
  return (Set<int> ids) async {
    if (ids.isEmpty) return;
    await (db.update(db.novels)..where((t) => t.id.isIn(ids))).write(
      const NovelsCompanion(inLibrary: Value(true)),
    );
    try {
      final covers = await ref.read(coverStorageProvider.future);
      final rows = await (db.select(
        db.novels,
      )..where((t) => t.id.isIn(ids))).get();
      for (final n in rows) {
        final url = n.coverUrl;
        if (url == null || url.isEmpty) continue;
        unawaited(
          covers
              .saveCover(novelId: n.id, coverUrl: url, sourceId: n.sourceId)
              .catchError(
                (Object e) => log.w('[library] cover re-save failed: $e'),
              ),
        );
      }
    } catch (e) {
      // Cover persistence unavailable (tests) — the network image shows.
      log.w('[library] covers not restored: $e');
    }
  };
});

/// `novelId → unread chapter count`. Stream-based; re-emits when any
/// `chapters` row mutates. Empty map until first emission.
final libraryUnreadCountsProvider = StreamProvider<Map<int, int>>((ref) {
  final db = ref.watch(databaseProvider);
  final novelId = db.chapters.novelId;
  final count = db.chapters.id.count();
  final query = db.selectOnly(db.chapters)
    ..addColumns([novelId, count])
    ..where(db.chapters.isRead.equals(false))
    ..groupBy([novelId]);
  return query.watch().map((rows) {
    final map = <int, int>{};
    for (final row in rows) {
      final nid = row.read(novelId);
      final c = row.read(count);
      if (nid != null && c != null) map[nid] = c;
    }
    return map;
  });
});

/// Novel ids the user has STARTED — any chapter read, or any chapter
/// with a saved reading position.
///
/// "Started" deliberately includes a partially-read chapter: a novel you
/// are 40% into chapter one is one you have started, and treating it as
/// untouched is the answer nobody expects.
final libraryStartedIdsProvider = StreamProvider<Set<int>>((ref) {
  final db = ref.watch(databaseProvider);
  final novelId = db.chapters.novelId;
  final query = db.selectOnly(db.chapters, distinct: true)
    ..addColumns([novelId])
    ..where(
      db.chapters.isRead.equals(true) |
          db.chapters.scrollPosition.isBiggerThanValue(0.0),
    );
  return query.watch().map(
    (rows) => {
      for (final r in rows)
        if (r.read(novelId) != null) r.read(novelId)!,
    },
  );
});

/// Novel ids with at least one bookmarked chapter.
final libraryBookmarkedIdsProvider = StreamProvider<Set<int>>((ref) {
  final db = ref.watch(databaseProvider);
  final novelId = db.chapters.novelId;
  final query = db.selectOnly(db.chapters, distinct: true)
    ..addColumns([novelId])
    ..where(db.chapters.isBookmarked.equals(true));
  return query.watch().map(
    (rows) => {
      for (final r in rows)
        if (r.read(novelId) != null) r.read(novelId)!,
    },
  );
});

/// Most recently opened chapter for any library novel — drives the
/// "Continue reading" FAB. Null when the user has never opened a
/// chapter of a library novel. Streams so the FAB updates as the
/// user reads more.
typedef ContinueReadingTarget = ({NovelEntity novel, ChapterEntity chapter});

final continueReadingProvider = StreamProvider<ContinueReadingTarget?>((ref) {
  final db = ref.watch(databaseProvider);
  final query =
      db.select(db.historyEntries).join([
          innerJoin(
            db.chapters,
            db.chapters.id.equalsExp(db.historyEntries.chapterId),
          ),
          innerJoin(db.novels, db.novels.id.equalsExp(db.chapters.novelId)),
        ])
        ..where(db.novels.inLibrary.equals(true))
        ..orderBy([
          OrderingTerm.desc(db.historyEntries.readAt),
          OrderingTerm.desc(db.historyEntries.id),
        ])
        ..limit(1);
  return query.watch().map((rows) {
    if (rows.isEmpty) return null;
    final row = rows.first;
    return (
      novel: row.readTable(db.novels),
      chapter: row.readTable(db.chapters),
    );
  });
});

/// Stream of `url`s that are already in the user's library for the
/// given `sourceId`. Used by Source Detail to mark browse-result cards
/// with the in-library bookmark glyph. Set is cheap to membership-test
/// per card in the grid builder.
// autoDispose so the per-source Drift subscription closes when the user
// leaves that Source Detail screen, instead of one staying open per
// source browsed for the session.
final inLibraryNovelUrlsProvider = StreamProvider.autoDispose
    .family<Set<String>, String>((ref, sourceId) {
      final db = ref.watch(databaseProvider);
      return (db.select(db.novels)..where(
            (t) => t.sourceId.equals(sourceId) & t.inLibrary.equals(true),
          ))
          .watch()
          .map((rows) => {for (final r in rows) r.url});
    });

/// `novelId → downloaded chapter count`. Joined query: count
/// `downloads` rows whose owning chapter belongs to each novel.
final libraryDownloadedCountsProvider = StreamProvider<Map<int, int>>((ref) {
  final db = ref.watch(databaseProvider);
  final novelId = db.chapters.novelId;
  final count = db.downloads.id.count();
  final query =
      db.selectOnly(db.downloads).join([
          innerJoin(
            db.chapters,
            db.chapters.id.equalsExp(db.downloads.chapterId),
          ),
        ])
        ..addColumns([novelId, count])
        ..where(db.downloads.status.equals('done'))
        ..groupBy([novelId]);
  return query.watch().map((rows) {
    final map = <int, int>{};
    for (final row in rows) {
      final nid = row.read(novelId);
      final c = row.read(count);
      if (nid != null && c != null) map[nid] = c;
    }
    return map;
  });
});
