// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Riverpod providers for the Updates tab.
//
// The feed: chapters of LIBRARY novels that were first fetched after the
// novel was added to the library — genuinely new, not the backlog that
// existed when it was added. Read and unread alike, as in Mihon: reading a
// chapter dims it rather than making it vanish from under the user. The
// update that finds them lives in `library_refresh_service.dart`
// (re-exported here for its callers).

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/database.dart';
import '../../../core/database/database_provider.dart';

export 'library_refresh_service.dart';

/// One row of the Updates feed — joined chapter + parent novel.
typedef UpdatesRow = ({ChapterEntity chapter, NovelEntity novel});

/// How far back the feed reaches — Mihon's three months. With read
/// chapters kept, the list would otherwise grow for as long as the app is
/// used.
const Duration kUpdatesWindow = Duration(days: 90);

/// Most rows the feed lists, as in Mihon.
const int kUpdatesLimit = 500;

/// The feed's lower bound. A provider so tests can pin it; the app takes
/// it once per launch, which is precise enough for a three-month window.
final updatesCutoffProvider = Provider<DateTime>(
  (ref) => DateTime.now().subtract(kUpdatesWindow),
);

/// The ONE definition of "an update": a library novel's chapter that was
/// first fetched (`dateFetch`) after the novel was added to the library
/// (`dateAddedToLibrary`) — genuinely new, not the backlog that existed
/// when the user added it — and inside the feed's window.
///
/// `dateFetch` rather than the source's `dateUpload`: many sources publish
/// unparseable relative dates, so `dateUpload` is often null.
///
/// Shared by the feed and the nav badge on purpose. They were written
/// separately once and drifted: the badge counted the whole unread
/// backlog while the feed listed only new chapters, so a library of any
/// size wore a permanent "99+" over a screen with nothing on it. Anything
/// that counts or lists updates goes through here.
Expression<bool> updatesFeedFilter(AppDatabase db, DateTime cutoff) =>
    db.novels.inLibrary.equals(true) &
    db.chapters.dateFetch.isNotNull() &
    db.chapters.dateFetch.isBiggerThan(db.novels.dateAddedToLibrary) &
    db.chapters.dateFetch.isBiggerThanValue(cutoff);

/// The updates still waiting to be read — what the nav badge counts: the
/// feed's own rows, minus the ones already read.
Expression<bool> updatesFilter(AppDatabase db, DateTime cutoff) =>
    updatesFeedFilter(db, cutoff) & db.chapters.isRead.equals(false);

/// The feed, newest fetch first. Chapters fetched together keep the
/// source's order.
final updatesProvider = StreamProvider<List<UpdatesRow>>((ref) {
  final db = ref.watch(databaseProvider);
  final cutoff = ref.watch(updatesCutoffProvider);
  final query =
      db.select(db.chapters).join([
          innerJoin(db.novels, db.novels.id.equalsExp(db.chapters.novelId)),
        ])
        ..where(updatesFeedFilter(db, cutoff))
        ..orderBy([
          OrderingTerm(
            expression: db.chapters.dateFetch,
            mode: OrderingMode.desc,
            nulls: NullsOrder.last,
          ),
          OrderingTerm(
            expression: db.chapters.dateUpload,
            mode: OrderingMode.desc,
            nulls: NullsOrder.last,
          ),
          OrderingTerm.asc(db.chapters.sourceOrder),
        ])
        ..limit(kUpdatesLimit);

  return query.watch().map(
    (rows) => rows
        .map(
          (row) => (
            chapter: row.readTable(db.chapters),
            novel: row.readTable(db.novels),
          ),
        )
        .toList(),
  );
});
