// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Removing novels the user only ever looked at.
//
// This deletes rows permanently, so what it REFUSES to touch matters far
// more than what it removes. Every negative case here is something the
// user would notice losing and could not get back.

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:novel/core/database/database.dart';
import 'package:novel/core/storage/database_cleanup.dart';

void main() {
  late AppDatabase db;
  late DatabaseCleanupService service;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    service = DatabaseCleanupService(db);
  });
  tearDown(() => db.close());

  Future<int> novel(String url, {bool inLibrary = false}) => db
      .into(db.novels)
      .insert(
        NovelsCompanion.insert(
          sourceId: 'src',
          url: url,
          title: url,
          inLibrary: Value(inLibrary),
        ),
      );

  Future<int> chapter(int novelId, String url, {bool read = false}) => db
      .into(db.chapters)
      .insert(
        ChaptersCompanion.insert(
          novelId: novelId,
          url: url,
          name: 'Ch',
          isRead: Value(read),
        ),
      );

  Future<List<String>> remainingUrls() async =>
      (await db.select(db.novels).get()).map((n) => n.url).toList();

  test('a novel opened once and never returned to is removed', () async {
    final id = await novel('https://x.test/browsed');
    await chapter(id, 'https://x.test/browsed/1');

    final summary = await service.run();
    expect(summary.novels, 1);
    expect(summary.chapters, 1);
    expect(await remainingUrls(), isEmpty);
  });

  test('a library novel is never touched', () async {
    await novel('https://x.test/kept', inLibrary: true);
    await service.run();
    expect(await remainingUrls(), ['https://x.test/kept']);
  });

  test('a novel with a READ chapter is kept', () async {
    // Reading progress the library entry does not carry.
    final id = await novel('https://x.test/read');
    await chapter(id, 'https://x.test/read/1', read: true);

    await service.run();
    expect(await remainingUrls(), ['https://x.test/read']);
  });

  test('a novel with history is kept', () async {
    final id = await novel('https://x.test/history');
    final ch = await chapter(id, 'https://x.test/history/1');
    await db
        .into(db.historyEntries)
        .insert(
          HistoryEntriesCompanion.insert(chapterId: ch, readAt: DateTime.now()),
        );

    await service.run();
    expect(await remainingUrls(), ['https://x.test/history']);
  });

  test('a novel with a DOWNLOAD is kept', () async {
    // The rows would cascade away and the files would not — and the next
    // storage reindex re-imports an orphaned folder through its
    // index.json AS A LIBRARY NOVEL. Deleting these would resurrect
    // them, worse than before.
    final id = await novel('https://x.test/downloaded');
    final ch = await chapter(id, 'https://x.test/downloaded/1');
    await db
        .into(db.downloads)
        .insert(DownloadsCompanion.insert(chapterId: ch, status: 'done'));

    await service.run();
    expect(await remainingUrls(), ['https://x.test/downloaded']);
  });

  test('chapters go with the novel, by cascade', () async {
    final id = await novel('https://x.test/browsed');
    await chapter(id, 'https://x.test/browsed/1');
    await chapter(id, 'https://x.test/browsed/2');

    await service.run();
    expect(
      await db.select(db.chapters).get(),
      isEmpty,
      reason: 'orphaned chapters were left behind',
    );
  });

  test('the preview matches what actually goes', () async {
    // The number shown in the confirm has to be the number removed, or
    // the dialog is lying about a destructive action.
    final a = await novel('https://x.test/a');
    await chapter(a, 'https://x.test/a/1');
    await chapter(a, 'https://x.test/a/2');
    await novel('https://x.test/b', inLibrary: true);
    final c = await novel('https://x.test/c');
    await chapter(c, 'https://x.test/c/1', read: true);

    final preview = await service.preview();
    final actual = await service.run();
    expect(preview, actual);
    expect(preview.novels, 1);
    expect(preview.chapters, 2);
  });

  test('running it on a clean database does nothing', () async {
    await novel('https://x.test/kept', inLibrary: true);
    expect(await service.run(), (novels: 0, chapters: 0));
    expect(await remainingUrls(), hasLength(1));
  });

  test('a second run finds nothing left', () async {
    final id = await novel('https://x.test/browsed');
    await chapter(id, 'https://x.test/browsed/1');
    await service.run();
    expect(await service.run(), (novels: 0, chapters: 0));
  });
}
