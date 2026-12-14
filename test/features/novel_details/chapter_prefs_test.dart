// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Per-novel chapter prefs — persisted in `novels.chapterPrefs` so a novel
// reopens in the filter/sort/display the user last chose for it.

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:novel/core/database/database.dart';
import 'package:novel/core/database/database_provider.dart';
import 'package:novel/features/novel_details/data/novel_details_notifier.dart';
import 'package:novel/features/novel_details/ui/chapter_options_sheet.dart';

void main() {
  group('ChapterPrefs encode/decode', () {
    test('round-trips every field', () {
      const prefs = ChapterPrefs(
        unread: ChapterFilterTri.include,
        downloaded: ChapterFilterTri.exclude,
        bookmarked: ChapterFilterTri.off,
        sortKey: ChapterSortKey.number,
        sortAscending: false,
        display: ChapterDisplayMode.chapterNumber,
      );
      final decoded = ChapterPrefs.decode(prefs.encode())!;
      expect(decoded.unread, ChapterFilterTri.include);
      expect(decoded.downloaded, ChapterFilterTri.exclude);
      expect(decoded.bookmarked, ChapterFilterTri.off);
      expect(decoded.sortKey, ChapterSortKey.number);
      expect(decoded.sortAscending, isFalse);
      expect(decoded.display, ChapterDisplayMode.chapterNumber);
    });

    test('null / blank / corrupt → null (falls back to defaults)', () {
      expect(ChapterPrefs.decode(null), isNull);
      expect(ChapterPrefs.decode(''), isNull);
      expect(ChapterPrefs.decode('not json'), isNull);
    });

    test('out-of-range indices are clamped, not crashed', () {
      final decoded = ChapterPrefs.decode('{"u":99,"sk":-3}')!;
      expect(decoded.unread, ChapterFilterTri.exclude); // clamped to max
      expect(decoded.sortKey, ChapterSortKey.source); // clamped to 0
    });

    test('a non-boolean sortAscending does NOT discard the whole record', () {
      // 1/0 or "true" must parse tolerantly instead of throwing (a throw
      // would drop every field to defaults via the outer catch).
      final d = ChapterPrefs.decode('{"sk":1,"sa":1,"dm":1}')!;
      expect(d.sortAscending, isTrue);
      expect(d.sortKey, ChapterSortKey.number); // preserved, not reset
      expect(d.display, ChapterDisplayMode.chapterNumber);
      expect(ChapterPrefs.decode('{"sa":0}')!.sortAscending, isFalse);
    });
  });

  test(
    'notifier.setChapterPrefs persists to the row and updates state',
    () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final id = await db
          .into(db.novels)
          .insert(
            NovelsCompanion.insert(
              sourceId: 'src',
              url: 'u',
              title: 'T',
              // everFetched → NovelDetails build() is cache-first (no network).
              lastUpdateCheck: Value(DateTime(2024, 1, 1)),
            ),
          );

      final c = ProviderContainer(
        overrides: [databaseProvider.overrideWithValue(db)],
      );
      addTearDown(c.dispose);

      await c.read(novelDetailsProvider(id).future);
      const prefs = ChapterPrefs(
        sortKey: ChapterSortKey.number,
        sortAscending: false,
        unread: ChapterFilterTri.include,
      );
      await c
          .read(novelDetailsProvider(id).notifier)
          .setChapterPrefs(prefs.encode());

      // Row persisted.
      final row = await (db.select(
        db.novels,
      )..where((t) => t.id.equals(id))).getSingle();
      final fromRow = ChapterPrefs.decode(row.chapterPrefs)!;
      expect(fromRow.sortKey, ChapterSortKey.number);
      expect(fromRow.sortAscending, isFalse);
      expect(fromRow.unread, ChapterFilterTri.include);

      // Cached notifier state also refreshed (for within-session reopen).
      final cached = c.read(novelDetailsProvider(id)).valueOrNull!.novel;
      expect(
        ChapterPrefs.decode(cached.chapterPrefs)!.sortKey,
        ChapterSortKey.number,
      );
    },
  );

  test('marking a chapter unread forgets where you were in it', () async {
    // The reader resumes from the saved paragraph before the fraction, so
    // "start again from the top" has to clear both.
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final novelId = await db
        .into(db.novels)
        .insert(
          NovelsCompanion.insert(
            sourceId: 'src',
            url: 'u',
            title: 'T',
            lastUpdateCheck: Value(DateTime(2024, 1, 1)),
          ),
        );
    final chapterId = await db
        .into(db.chapters)
        .insert(
          ChaptersCompanion.insert(
            novelId: novelId,
            url: 'c1',
            name: 'Chapter 1',
            scrollPosition: const Value(0.4),
          ),
        );
    await db
        .into(db.readingPositions)
        .insert(
          ReadingPositionsCompanion.insert(
            chapterId: Value(chapterId),
            item: 30,
            itemOffset: 0.5,
          ),
        );
    final c = ProviderContainer(
      overrides: [databaseProvider.overrideWithValue(db)],
    );
    addTearDown(c.dispose);
    await c.read(novelDetailsProvider(novelId).future);

    await c
        .read(novelDetailsProvider(novelId).notifier)
        .setChapterRead(chapterId, false);

    expect(await db.select(db.readingPositions).get(), isEmpty);
  });
}
