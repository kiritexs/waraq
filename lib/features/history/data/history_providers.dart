// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Riverpod providers for the History tab — Phase 4.5.
//
// The Reader's `recordOpen()` writes a row into `history_entries` per
// CHAPTER opened. This file joins `history_entries × chapters × novels`
// so the History tab can render entries with novel-level context (title,
// cover) and chapter-level context (name, isRead), and reduces them to
// one row per novel — the most recent chapter.
//
// Storing per chapter while showing per novel is what gives the feed's
// swipe two meaningful tiers: removing the visible entry falls back to
// the chapter read before it, and removing the novel clears them all.
//
// Drift's `select(...).join([...]).watch()` returns a live stream of
// typed-row results; mapping into a record gives the UI a clean shape
// without exposing Drift internals.

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/database.dart';
import '../../../core/database/database_provider.dart';

/// One row of the History feed — the `history_entries` record itself
/// plus enough chapter/novel context to render the row + resume reading.
typedef HistoryRow = ({
  HistoryEntity history,
  ChapterEntity chapter,
  NovelEntity novel,
});

/// Keeps only each novel's most recent entry.
///
/// `history_entries` holds a row per CHAPTER — that is what lets "remove
/// this chapter" fall back to showing the one read before it, instead of
/// dropping the novel out of the feed entirely. The feed itself is still
/// a per-novel digest (one row per novel, Mihon's shape), so the digest
/// is produced here rather than by throwing chapter rows away on write.
///
/// Ranked in ONE uncorrelated pass, then matched by id.
///
/// The obvious spelling — a correlated `WHERE history_entries.id = (SELECT
/// ... WHERE c2.novel_id = chapters.novel_id ...)` — re-runs the subquery
/// for every candidate row, and SQLite does not memoize it per novel. That
/// is quadratic in (history rows × chapters per novel), and history now
/// grows by a row per chapter read. Measured on this schema, with every
/// index it wants already present:
///
///   1 200 entries →   74 ms  vs   5 ms
///   6 000 entries →  774 ms  vs  15 ms
///  15 000 entries → 3018 ms  vs  30 ms
///
/// The database runs on the MAIN isolate (`connection.dart` uses
/// `NativeDatabase`, not `createInBackground`), and this provider is not
/// autoDispose while Drift re-runs it on any write to the three joined
/// tables — including the reader's scroll-position debounce. So the left
/// column is a UI freeze every couple of seconds, not background work.
///
/// Also NOT `GROUP BY novel_id HAVING read_at = MAX(read_at)`: drift
/// stores `DateTime` as unix SECONDS, so two chapters opened in the same
/// second tie, and that form then picks an arbitrary row. The window
/// function keeps the same `read_at DESC, id DESC` tiebreak as the ORDER
/// BY below, so the chosen row and the sort always agree — pinned by a
/// test that seeds three entries sharing one timestamp.
final _latestPerNovel = CustomExpression<bool>(
  'history_entries.id IN ('
  'SELECT id FROM ('
  'SELECT h2.id AS id, ROW_NUMBER() OVER ('
  'PARTITION BY c2.novel_id '
  'ORDER BY h2.read_at DESC, h2.id DESC) AS rn '
  'FROM history_entries h2 '
  'INNER JOIN chapters c2 ON c2.id = h2.chapter_id'
  ') WHERE rn = 1)',
);

JoinedSelectStatement<HasResultSet, dynamic> _feedQuery(AppDatabase db) {
  return db.select(db.historyEntries).join([
      innerJoin(
        db.chapters,
        db.chapters.id.equalsExp(db.historyEntries.chapterId),
      ),
      innerJoin(db.novels, db.novels.id.equalsExp(db.chapters.novelId)),
    ])
    ..where(_latestPerNovel)
    ..orderBy([
      OrderingTerm.desc(db.historyEntries.readAt),
      // Stable tiebreak: two entries in the same instant keep a fixed
      // order across stream re-emissions instead of swapping.
      OrderingTerm.desc(db.historyEntries.id),
    ]);
}

List<HistoryRow> _toRows(AppDatabase db, List<TypedResult> rows) {
  return rows
      .map(
        (row) => (
          history: row.readTable(db.historyEntries),
          chapter: row.readTable(db.chapters),
          novel: row.readTable(db.novels),
        ),
      )
      .toList();
}

/// One-shot read of the feed, through the SAME query the stream uses.
///
/// Exists for tests: asserting on `historyEntriesProvider.future` after a
/// write races Drift's re-emission, so the read can land on either side
/// of the change. This settles first and answers about the database as
/// it is now.
Future<List<HistoryRow>> readHistoryFeed(AppDatabase db) async =>
    _toRows(db, await _feedQuery(db).get());

final historyEntriesProvider = StreamProvider<List<HistoryRow>>((ref) {
  final db = ref.watch(databaseProvider);
  return _feedQuery(db).watch().map((rows) => _toRows(db, rows));
});

/// Wipes every row in `history_entries` and returns the rows it removed,
/// so Undo can hand them to [restoreHistoryEntriesProvider]. One
/// transaction: a read started mid-clear can neither miss a row the delete
/// takes nor see one it already took. `chapters.lastReadAt` + `isRead`
/// are NOT touched — the feed clears but reading state is preserved.
final clearHistoryProvider = Provider<Future<List<HistoryEntity>> Function()>((
  ref,
) {
  final db = ref.watch(databaseProvider);
  return () => db.transaction(() async {
    final removed = await db.select(db.historyEntries).get();
    await db.delete(db.historyEntries).go();
    return removed;
  });
});

/// Deletes a SINGLE history entry by its id (swipe-to-remove on the feed).
/// The joined stream re-emits without it, so the row disappears. Reading
/// state (`chapters.isRead` / `lastReadAt`) is untouched — only the feed
/// entry is removed.
final deleteHistoryEntryProvider = Provider<Future<void> Function(int)>((ref) {
  final db = ref.watch(databaseProvider);
  return (int id) =>
      (db.delete(db.historyEntries)..where((t) => t.id.equals(id))).go();
});

/// Deletes EVERY history entry for a novel — the full-swipe tier.
///
/// Returns the rows it removed so Undo can put them all back; a caller
/// that ignores the result still gets the delete. Reading state
/// (`chapters.isRead` / `lastReadAt`) is untouched, exactly as with the
/// single-entry delete: this clears the feed, it does not un-read
/// anything.
final deleteNovelHistoryProvider =
    Provider<Future<List<HistoryEntity>> Function(int)>((ref) {
      final db = ref.watch(databaseProvider);
      return (int novelId) async {
        return db.transaction(() async {
          // Read the rows BEFORE deleting: after the delete there is
          // nothing left to reconstruct Undo from.
          final rows =
              await (db.select(db.historyEntries).join([
                    innerJoin(
                      db.chapters,
                      db.chapters.id.equalsExp(db.historyEntries.chapterId),
                    ),
                  ])..where(db.chapters.novelId.equals(novelId)))
                  .map((row) => row.readTable(db.historyEntries))
                  .get();
          if (rows.isEmpty) return rows;
          // Set-based delete rather than one statement per row — a novel
          // read end to end has as many entries as it has chapters.
          await db.customUpdate(
            'DELETE FROM history_entries WHERE chapter_id IN '
            '(SELECT id FROM chapters WHERE novel_id = ?)',
            variables: [Variable.withInt(novelId)],
            updates: {db.historyEntries},
          );
          return rows;
        });
      };
    });

/// Deletes a SET of entries — selection mode, chapter scope.
///
/// One statement rather than a loop of single deletes: the feed is a
/// stream, so N deletes would make it re-emit and rebuild N times while
/// the user watches. Returns the removed rows so one Undo puts the whole
/// selection back.
final deleteHistoryEntriesProvider =
    Provider<Future<List<HistoryEntity>> Function(Set<int>)>((ref) {
      final db = ref.watch(databaseProvider);
      return (Set<int> ids) async {
        if (ids.isEmpty) return const [];
        return db.transaction(() async {
          final rows = await (db.select(
            db.historyEntries,
          )..where((t) => t.id.isIn(ids))).get();
          if (rows.isEmpty) return rows;
          await (db.delete(
            db.historyEntries,
          )..where((t) => t.id.isIn(ids))).go();
          return rows;
        });
      };
    });

/// Deletes every entry belonging to the NOVELS the given entries came
/// from — selection mode, novel scope. Picking three rows and choosing
/// "their whole novels" clears everything those three novels ever put in
/// the feed, which is the point of naming the scope in words.
final deleteHistoryNovelsProvider =
    Provider<Future<List<HistoryEntity>> Function(Set<int>)>((ref) {
      final db = ref.watch(databaseProvider);
      return (Set<int> novelIds) async {
        if (novelIds.isEmpty) return const [];
        return db.transaction(() async {
          final rows =
              await (db.select(db.historyEntries).join([
                    innerJoin(
                      db.chapters,
                      db.chapters.id.equalsExp(db.historyEntries.chapterId),
                    ),
                  ])..where(db.chapters.novelId.isIn(novelIds)))
                  .map((row) => row.readTable(db.historyEntries))
                  .get();
          if (rows.isEmpty) return rows;
          await db.customUpdate(
            'DELETE FROM history_entries WHERE chapter_id IN '
            '(SELECT id FROM chapters WHERE novel_id IN '
            '(${List.filled(novelIds.length, '?').join(',')}))',
            variables: [for (final id in novelIds) Variable.withInt(id)],
            updates: {db.historyEntries},
          );
          return rows;
        });
      };
    });

/// Puts removed entries back (every Undo here: a swipe, a selection,
/// Clear all). One transaction, so the feed re-emits once and the checks
/// below see a stable table.
///
/// Skips what can no longer go back as it was, rather than failing the
/// whole Undo on it:
/// - a chapter deleted meanwhile (a library update can remove chapters):
///   its row would break the foreign key and sink the batch;
/// - a chapter read again meanwhile: it already has a newer entry, and
///   the reader keeps ONE entry per chapter (`reader_notifier.dart`).
final restoreHistoryEntriesProvider =
    Provider<Future<void> Function(List<HistoryEntity>)>((ref) {
      final db = ref.watch(databaseProvider);
      return (List<HistoryEntity> entries) async {
        if (entries.isEmpty) return;
        await db.transaction(() async {
          final ids = {for (final e in entries) e.chapterId}.toList();
          final alive = <int>{};
          final taken = <int>{};
          // Chunked: one query per 500 ids stays far under SQLite's
          // bound-variable limit however long the history was.
          for (var i = 0; i < ids.length; i += 500) {
            final chunk = ids.sublist(i, (i + 500).clamp(0, ids.length));
            final chapters = db.selectOnly(db.chapters)
              ..addColumns([db.chapters.id])
              ..where(db.chapters.id.isIn(chunk));
            alive.addAll([
              for (final r in await chapters.get()) r.read(db.chapters.id)!,
            ]);
            final history = db.selectOnly(db.historyEntries)
              ..addColumns([db.historyEntries.chapterId])
              ..where(db.historyEntries.chapterId.isIn(chunk));
            taken.addAll([
              for (final r in await history.get())
                r.read(db.historyEntries.chapterId)!,
            ]);
          }
          await db.batch((batch) {
            for (final entry in entries) {
              if (!alive.contains(entry.chapterId)) continue;
              // `add` also skips a second entry for one chapter in the list.
              if (!taken.add(entry.chapterId)) continue;
              batch.insert(
                db.historyEntries,
                HistoryEntriesCompanion.insert(
                  chapterId: entry.chapterId,
                  readAt: entry.readAt,
                  readingDurationMs: Value(entry.readingDurationMs),
                ),
              );
            }
          });
        });
      };
    });

/// Re-inserts a removed history entry (the swipe's Undo action). Keeps the
/// original `chapterId` + `readAt` (+ duration) so it lands back in the
/// same date bucket / position; the row gets a fresh auto id, which is
/// fine — nothing references history-entry ids.
final restoreHistoryEntryProvider =
    Provider<Future<void> Function(HistoryEntity)>((ref) {
      final restoreAll = ref.watch(restoreHistoryEntriesProvider);
      return (HistoryEntity entry) => restoreAll([entry]);
    });
