// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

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

  // ── The two swipe tiers ────────────────────────────────────────────
  //
  // History keeps a row per CHAPTER while the feed shows one row per
  // NOVEL. That is the whole reason the two tiers can differ: the medium
  // swipe drops the newest chapter and the row falls back to the one
  // read before it; the full swipe takes the novel out of the feed
  // altogether.
  group('per-novel feed digest', () {
    Future<({int novelId, int first, int second})> seedTwoChapters() async {
      final novelId = await db
          .into(db.novels)
          .insert(
            NovelsCompanion.insert(sourceId: 's', url: 'n1', title: 'Novel'),
          );
      final first = await db
          .into(db.chapters)
          .insert(
            ChaptersCompanion.insert(novelId: novelId, url: '/c1', name: 'C1'),
          );
      final second = await db
          .into(db.chapters)
          .insert(
            ChaptersCompanion.insert(novelId: novelId, url: '/c2', name: 'C2'),
          );
      await db
          .into(db.historyEntries)
          .insert(
            HistoryEntriesCompanion.insert(
              chapterId: first,
              readAt: DateTime(2024, 1, 1),
            ),
          );
      await db
          .into(db.historyEntries)
          .insert(
            HistoryEntriesCompanion.insert(
              chapterId: second,
              readAt: DateTime(2024, 1, 2),
            ),
          );
      return (novelId: novelId, first: first, second: second);
    }

    test('shows one row per novel — the most recent chapter', () async {
      final seeded = await seedTwoChapters();

      final rows = await readHistoryFeed(db);

      expect(rows, hasLength(1));
      expect(rows.single.chapter.id, seeded.second);
      // Both entries are still ON DISK; only the feed collapses them.
      expect(await db.select(db.historyEntries).get(), hasLength(2));
    });

    test(
      'removing the newest entry falls back to the previous chapter',
      () async {
        // The medium swipe. Before history was stored per chapter this
        // could only drop the novel out of the feed entirely.
        final seeded = await seedTwoChapters();
        final newest = await readHistoryFeed(db);

        await c.read(deleteHistoryEntryProvider)(newest.single.history.id);

        final after = await readHistoryFeed(db);
        expect(after, hasLength(1));
        expect(after.single.chapter.id, seeded.first);
      },
    );

    test('removing the novel takes every entry, and hands them back', () async {
      // The full swipe, plus its Undo: the rows have to come back out of
      // the delete or there is nothing left to restore from.
      final seeded = await seedTwoChapters();

      final removed = await c.read(deleteNovelHistoryProvider)(seeded.novelId);

      expect(removed, hasLength(2));
      expect(await db.select(db.historyEntries).get(), isEmpty);
      expect(await readHistoryFeed(db), isEmpty);

      await c.read(restoreHistoryEntriesProvider)(removed);

      final restored = await db.select(db.historyEntries).get();
      expect(restored, hasLength(2));
      expect(restored.map((e) => e.chapterId).toSet(), {
        seeded.first,
        seeded.second,
      });
      // Back to the newest chapter, in the same place in the feed.
      final feed = await readHistoryFeed(db);
      expect(feed.single.chapter.id, seeded.second);
    });

    test('picks a deterministic row when read_at ties', () async {
      // drift stores DateTime as unix SECONDS, so chapters opened in the
      // same second collide. The digest ranks by `read_at DESC, id DESC`,
      // the same tiebreak the feed sorts by — a `GROUP BY ... HAVING
      // read_at = MAX(read_at)` spelling would pick an arbitrary row here
      // and the feed would show one chapter while sorting as another.
      final novelId = await db
          .into(db.novels)
          .insert(
            NovelsCompanion.insert(sourceId: 's', url: 'n1', title: 'Novel'),
          );
      final sameInstant = DateTime(2024, 5, 5, 10, 30, 15);
      var lastEntryId = 0;
      var lastChapterId = 0;
      for (var i = 0; i < 3; i++) {
        lastChapterId = await db
            .into(db.chapters)
            .insert(
              ChaptersCompanion.insert(
                novelId: novelId,
                url: '/tie$i',
                name: 'T$i',
              ),
            );
        lastEntryId = await db
            .into(db.historyEntries)
            .insert(
              HistoryEntriesCompanion.insert(
                chapterId: lastChapterId,
                readAt: sameInstant,
              ),
            );
      }

      final feed = await readHistoryFeed(db);

      expect(feed, hasLength(1));
      expect(feed.single.history.id, lastEntryId);
      expect(feed.single.chapter.id, lastChapterId);
    });

    test('removing one novel leaves another novel alone', () async {
      final mine = await seedTwoChapters();
      final otherNovel = await db
          .into(db.novels)
          .insert(
            NovelsCompanion.insert(sourceId: 's', url: 'n2', title: 'Other'),
          );
      final otherChapter = await db
          .into(db.chapters)
          .insert(
            ChaptersCompanion.insert(
              novelId: otherNovel,
              url: '/o1',
              name: 'O1',
            ),
          );
      await db
          .into(db.historyEntries)
          .insert(
            HistoryEntriesCompanion.insert(
              chapterId: otherChapter,
              readAt: DateTime(2024, 1, 3),
            ),
          );

      await c.read(deleteNovelHistoryProvider)(mine.novelId);

      final feed = await readHistoryFeed(db);
      expect(feed, hasLength(1));
      expect(feed.single.chapter.id, otherChapter);
    });
  });

  group('Undo after the world moved on', () {
    Future<int> chapter(int novelId, String url) => db
        .into(db.chapters)
        .insert(
          ChaptersCompanion.insert(novelId: novelId, url: url, name: url),
        );

    Future<void> history(int chapterId, DateTime at) => db
        .into(db.historyEntries)
        .insert(
          HistoryEntriesCompanion.insert(chapterId: chapterId, readAt: at),
        );

    test('clear all, then Undo: every entry comes back', () async {
      final novel = await db
          .into(db.novels)
          .insert(NovelsCompanion.insert(sourceId: 's', url: 'n', title: 't'));
      final a = await chapter(novel, '/a');
      final b = await chapter(novel, '/b');
      await history(a, DateTime(2026, 1, 1));
      await history(b, DateTime(2026, 1, 2));

      final removed = await c.read(clearHistoryProvider)();
      expect(removed, hasLength(2));
      expect(await db.select(db.historyEntries).get(), isEmpty);

      await c.read(restoreHistoryEntriesProvider)(removed);
      final back = await db.select(db.historyEntries).get();
      expect(
        back.map((h) => (h.chapterId, h.readAt)),
        unorderedEquals([(a, DateTime(2026, 1, 1)), (b, DateTime(2026, 1, 2))]),
      );
    });

    test(
      'a chapter deleted meanwhile is skipped, not the whole Undo',
      () async {
        // A library update removed a chapter while the Undo toast was up:
        // its row would break the foreign key and fail every other row too.
        final novel = await db
            .into(db.novels)
            .insert(
              NovelsCompanion.insert(sourceId: 's', url: 'n', title: 't'),
            );
        final kept = await chapter(novel, '/kept');
        final gone = await chapter(novel, '/gone');
        await history(kept, DateTime(2026, 1, 1));
        await history(gone, DateTime(2026, 1, 2));
        final removed = await c.read(clearHistoryProvider)();

        await (db.delete(db.chapters)..where((t) => t.id.equals(gone))).go();
        await c.read(restoreHistoryEntriesProvider)(removed);

        final back = await db.select(db.historyEntries).get();
        expect(back.map((h) => h.chapterId), [kept]);
      },
    );

    test(
      'a chapter read again meanwhile keeps its newer entry, no duplicate',
      () async {
        final novel = await db
            .into(db.novels)
            .insert(
              NovelsCompanion.insert(sourceId: 's', url: 'n', title: 't'),
            );
        final ch = await chapter(novel, '/c');
        await history(ch, DateTime(2026, 1, 1));
        final removed = await c.read(clearHistoryProvider)();

        // Read again before Undo: the reader wrote a fresh entry.
        await history(ch, DateTime(2026, 3, 1));
        await c.read(restoreHistoryEntriesProvider)(removed);

        final back = await db.select(db.historyEntries).get();
        expect(back, hasLength(1));
        expect(back.single.readAt, DateTime(2026, 3, 1));
      },
    );
  });
}
