// Riverpod providers for the History tab — Phase 4.5.
//
// The Reader's `markAsRead()` inserts a row into `history_entries` on
// every 95 %-scroll. This file joins `history_entries × chapters ×
// novels` so the History tab can render entries with novel-level
// context (title, cover) and chapter-level context (name, isRead).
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

final historyEntriesProvider = StreamProvider<List<HistoryRow>>((ref) {
  final db = ref.watch(databaseProvider);
  final query =
      db.select(db.historyEntries).join([
        innerJoin(
          db.chapters,
          db.chapters.id.equalsExp(db.historyEntries.chapterId),
        ),
        innerJoin(db.novels, db.novels.id.equalsExp(db.chapters.novelId)),
      ])..orderBy([
        OrderingTerm.desc(db.historyEntries.readAt),
        // Stable tiebreak: two entries in the same instant keep a fixed
        // order across stream re-emissions instead of swapping.
        OrderingTerm.desc(db.historyEntries.id),
      ]);

  return query.watch().map(
    (rows) => rows.map((row) {
      return (
        history: row.readTable(db.historyEntries),
        chapter: row.readTable(db.chapters),
        novel: row.readTable(db.novels),
      );
    }).toList(),
  );
});

/// Wipes every row in `history_entries`. Exposed as a Riverpod
/// callback so the AppBar Clear-history action can call it without
/// constructing a service. `chapters.lastReadAt` + `isRead` are NOT
/// touched — the feed clears but reading state is preserved.
final clearHistoryProvider = Provider<Future<void> Function()>((ref) {
  final db = ref.watch(databaseProvider);
  return () => db.delete(db.historyEntries).go();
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

/// Re-inserts a removed history entry (the swipe's Undo action). Keeps the
/// original `chapterId` + `readAt` (+ duration) so it lands back in the
/// same date bucket / position; the row gets a fresh auto id, which is
/// fine — nothing references history-entry ids.
final restoreHistoryEntryProvider =
    Provider<Future<void> Function(HistoryEntity)>((ref) {
      final db = ref.watch(databaseProvider);
      return (HistoryEntity entry) async {
        await db
            .into(db.historyEntries)
            .insert(
              HistoryEntriesCompanion.insert(
                chapterId: entry.chapterId,
                readAt: entry.readAt,
                readingDurationMs: Value(entry.readingDurationMs),
              ),
            );
      };
    });
