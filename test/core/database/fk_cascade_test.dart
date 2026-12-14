// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Foreign-key cascade integrity. The schema declares
// `onDelete: KeyAction.cascade` on the novel→chapter→{history,download}
// chain (+ plugin→settings, category links); `PRAGMA foreign_keys = ON`
// is set in beforeOpen. These pins ensure a delete doesn't orphan rows
// (which would, e.g., leave history pointing at a gone chapter, or a
// download row whose file can never be reached for cleanup).

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:novel/core/database/database.dart';

void main() {
  late AppDatabase db;

  setUp(() => db = AppDatabase.forTesting(NativeDatabase.memory()));
  tearDown(() => db.close());

  Future<int> seedNovel() => db
      .into(db.novels)
      .insert(
        NovelsCompanion.insert(
          sourceId: 'src',
          url: 'https://x.test/n',
          title: 'N',
        ),
      );

  Future<int> seedChapter(int novelId, String url) => db
      .into(db.chapters)
      .insert(ChaptersCompanion.insert(novelId: novelId, url: url, name: 'Ch'));

  test('PRAGMA foreign_keys is ON for the test database', () async {
    final row = await db.customSelect('PRAGMA foreign_keys').getSingle();
    expect(row.data.values.first, 1);
  });

  test('deleting a novel cascades to its chapters', () async {
    final n = await seedNovel();
    await seedChapter(n, 'a');
    await seedChapter(n, 'b');
    expect((await db.select(db.chapters).get()).length, 2);

    await (db.delete(db.novels)..where((t) => t.id.equals(n))).go();
    expect((await db.select(db.chapters).get()), isEmpty);
  });

  test('deleting a chapter cascades to its history + download rows', () async {
    final n = await seedNovel();
    final c = await seedChapter(n, 'a');
    await db
        .into(db.historyEntries)
        .insert(
          HistoryEntriesCompanion.insert(chapterId: c, readAt: DateTime(2026)),
        );
    await db
        .into(db.downloads)
        .insert(DownloadsCompanion.insert(chapterId: c, status: 'done'));

    await (db.delete(db.chapters)..where((t) => t.id.equals(c))).go();

    expect(await db.select(db.historyEntries).get(), isEmpty);
    expect(await db.select(db.downloads).get(), isEmpty);
  });

  test(
    'deleting a novel cascades all the way to history + downloads',
    () async {
      final n = await seedNovel();
      final c = await seedChapter(n, 'a');
      await db
          .into(db.historyEntries)
          .insert(
            HistoryEntriesCompanion.insert(
              chapterId: c,
              readAt: DateTime(2026),
            ),
          );
      await db
          .into(db.downloads)
          .insert(DownloadsCompanion.insert(chapterId: c, status: 'done'));

      await (db.delete(db.novels)..where((t) => t.id.equals(n))).go();

      expect(await db.select(db.chapters).get(), isEmpty);
      expect(await db.select(db.historyEntries).get(), isEmpty);
      expect(await db.select(db.downloads).get(), isEmpty);
    },
  );
}
