// Riverpod providers for the Updates tab.
//
// The feed: chapters of LIBRARY novels that were first fetched after the
// novel was added to the library — genuinely new, not the backlog that
// existed when it was added. The update that finds them lives in
// `library_refresh_service.dart` (re-exported here for its callers).

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/database.dart';
import '../../../core/database/database_provider.dart';

export 'library_refresh_service.dart';

/// One row of the Updates feed — joined chapter + parent novel.
typedef UpdatesRow = ({ChapterEntity chapter, NovelEntity novel});

/// The ONE definition of "an update": a library novel's UNREAD chapter
/// that was first fetched (`dateFetch`) after the novel was added to
/// the library (`dateAddedToLibrary`) — i.e. genuinely new, not the
/// backlog that already existed when the user added it.
///
/// Shared by the feed and the nav badge on purpose. They were written
/// separately once and drifted: the badge counted the whole unread
/// backlog while the feed listed only new chapters, so a library of any
/// size wore a permanent "99+" over a screen with nothing on it, and
/// no action the user could take would clear it. Anything that counts
/// or lists updates goes through here.
Expression<bool> updatesFilter(AppDatabase db) =>
    db.novels.inLibrary.equals(true) &
    db.chapters.isRead.equals(false) &
    db.chapters.dateFetch.isNotNull() &
    db.chapters.dateFetch.isBiggerThan(db.novels.dateAddedToLibrary);

/// Streams unread chapters from library novels, ordered by
/// `date_upload` desc. Chapters without an explicit `date_upload` come
/// last (SQLite sorts `NULL` first under DESC; we coerce via the
/// secondary sort on `sourceOrder` to keep order stable).
final updatesProvider = StreamProvider<List<UpdatesRow>>((ref) {
  final db = ref.watch(databaseProvider);
  final query =
      db.select(db.chapters).join([
          innerJoin(db.novels, db.novels.id.equalsExp(db.chapters.novelId)),
        ])
        // `dateFetch` (not the source's `dateUpload`) is the boundary
        // because many sources publish unparseable relative dates →
        // null `dateUpload`. See [updatesFilter].
        ..where(updatesFilter(db))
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
        ]);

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
