// Swipe-to-remove on the History feed. deleteHistoryEntryProvider removes a
// single entry (leaving chapter reading-state intact); restoreHistoryEntry-
// Provider re-inserts it — the snackbar's Undo.

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:novel/core/database/database.dart';
import 'package:novel/core/database/database_provider.dart';
import 'package:novel/features/history/data/history_providers.dart';

void main() {
  late AppDatabase db;
  late ProviderContainer c;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    c = ProviderContainer(overrides: [databaseProvider.overrideWithValue(db)]);
  });
  tearDown(() async {
    c.dispose();
    await db.close();
  });

  Future<int> seedChapter() async {
    final novelId = await db
        .into(db.novels)
        .insert(NovelsCompanion.insert(sourceId: 's', url: 'u', title: 't'));
    return db
        .into(db.chapters)
        .insert(
          ChaptersCompanion.insert(
            novelId: novelId,
            url: '/c1',
            name: 'C1',
            isRead: const Value(true),
          ),
        );
  }

  test('delete removes one entry; chapter read-state is untouched', () async {
    final chapterId = await seedChapter();
    final id = await db
        .into(db.historyEntries)
        .insert(
          HistoryEntriesCompanion.insert(
            chapterId: chapterId,
            readAt: DateTime(2024, 1, 1),
          ),
        );

    await c.read(deleteHistoryEntryProvider)(id);

    expect(await db.select(db.historyEntries).get(), isEmpty);
    // Reading state preserved — only the feed entry was removed.
    final ch = await (db.select(
      db.chapters,
    )..where((t) => t.id.equals(chapterId))).getSingle();
    expect(ch.isRead, isTrue);
  });

  test('restore re-inserts the removed entry (Undo)', () async {
    final chapterId = await seedChapter();
    final id = await db
        .into(db.historyEntries)
        .insert(
          HistoryEntriesCompanion.insert(
            chapterId: chapterId,
            readAt: DateTime(2024, 6, 1),
            readingDurationMs: const Value(1234),
          ),
        );
    final entry = await (db.select(
      db.historyEntries,
    )..where((t) => t.id.equals(id))).getSingle();

    await c.read(deleteHistoryEntryProvider)(id);
    expect(await db.select(db.historyEntries).get(), isEmpty);

    await c.read(restoreHistoryEntryProvider)(entry);
    final rows = await db.select(db.historyEntries).get();
    expect(rows, hasLength(1));
    expect(rows.single.chapterId, chapterId);
    expect(rows.single.readAt, DateTime(2024, 6, 1));
    expect(rows.single.readingDurationMs, 1234);
  });

  test('delete affects only the swiped entry; siblings remain', () async {
    final chapterId = await seedChapter();
    final id1 = await db
        .into(db.historyEntries)
        .insert(
          HistoryEntriesCompanion.insert(
            chapterId: chapterId,
            readAt: DateTime(2024, 1, 1),
          ),
        );
    await db
        .into(db.historyEntries)
        .insert(
          HistoryEntriesCompanion.insert(
            chapterId: chapterId,
            readAt: DateTime(2024, 2, 1),
          ),
        );

    await c.read(deleteHistoryEntryProvider)(id1);

    final rows = await db.select(db.historyEntries).get();
    expect(rows, hasLength(1));
    expect(rows.single.readAt, DateTime(2024, 2, 1));
  });
}
