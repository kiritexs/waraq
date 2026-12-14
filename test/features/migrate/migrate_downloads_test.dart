// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// What happens to downloaded files after a novel is migrated.
//
// Migration moves the download ROWS onto the target novel's chapters,
// but the FILES stay where they were written — under the old novel's
// folder, which is keyed by the old novel's URL. That is a deliberate
// trade (moving files would be I/O inside a database transaction), and
// it is fine on its own.
//
// What is not fine is what a later storage reindex made of it. The old
// novel row still exists (migration retires it rather than deleting it,
// so the move can be undone), its chapters still exist, and they now
// have no download rows — so the forward pass saw their files as
// orphans and adopted them a SECOND time. Two download rows then point
// at one file, and deleting either one removes the file out from under
// the other: a download the user never touched silently stops working.

import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:novel/core/database/database.dart';
import 'package:novel/core/plugins/plugin_service.dart';
import 'package:novel/features/downloads/data/download_service.dart';
import 'package:novel/features/downloads/data/local_chapter_store.dart';

class _FakePlugins implements PluginService {
  @override
  Future<Map<String, dynamic>> getChapter(String sourceId, String url) async =>
      {
        'paragraphs': ['Body.'],
      };

  @override
  dynamic noSuchMethod(Invocation i) =>
      throw UnimplementedError('${i.memberName}');
}

void main() {
  late AppDatabase db;
  late Directory tmp;
  late DownloadService service;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    tmp = Directory.systemTemp.createTempSync('waraq_migrate_dl_');
    service = DownloadService(
      db: db,
      plugins: () async => _FakePlugins(),
      storeProvider: () async => LocalChapterStore(tmp),
      retryBackoff: (_) => Duration.zero,
    );
  });

  tearDown(() async {
    await db.close();
    if (tmp.existsSync()) tmp.deleteSync(recursive: true);
  });

  Future<int> novel(String url, String title, {bool inLibrary = true}) => db
      .into(db.novels)
      .insert(
        NovelsCompanion.insert(
          sourceId: 'src',
          url: url,
          title: title,
          inLibrary: Value(inLibrary),
        ),
      );

  Future<int> chapter(int novelId, String url) => db
      .into(db.chapters)
      .insert(
        ChaptersCompanion.insert(novelId: novelId, url: url, name: 'Chapter 1'),
      );

  Future<void> settle() async {
    for (var i = 0; i < 200; i++) {
      final pending = await (db.select(
        db.downloads,
      )..where((t) => t.status.isIn(['queued', 'downloading']))).get();
      if (pending.isEmpty) return;
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    fail('the queue never drained');
  }

  test('a reindex after a migration does not adopt one file twice', () async {
    // Old novel with a downloaded chapter.
    final oldId = await novel('https://x.test/old', 'Old Source Copy');
    final oldChapter = await chapter(oldId, 'https://x.test/old/1');
    await service.enqueue(oldChapter);
    await settle();

    final before = await db.select(db.downloads).getSingle();
    expect(before.localPath, isNotNull);

    // Migration, in the shape the service leaves things: the target
    // novel and chapter exist, the download row is repointed at the
    // target chapter, and the old novel is retired but NOT deleted.
    final newId = await novel('https://x.test/new', 'New Source Copy');
    final newChapter = await chapter(newId, 'https://x.test/new/1');
    await (db.update(db.downloads)
          ..where((t) => t.chapterId.equals(oldChapter)))
        .write(DownloadsCompanion(chapterId: Value(newChapter)));
    await (db.update(db.novels)..where((t) => t.id.equals(oldId))).write(
      const NovelsCompanion(inLibrary: Value(false)),
    );

    await service.reindexStorage();

    final rows = await db.select(db.downloads).get();
    expect(
      rows,
      hasLength(1),
      reason: 'the file was adopted a second time for the old chapter',
    );
    expect(rows.single.chapterId, newChapter);
  });

  test('a genuinely orphaned file is still adopted', () async {
    // The guard must not disable recovery: a file with NO download row
    // pointing at it is exactly what the forward pass exists for.
    final id = await novel('https://x.test/n', 'A Novel');
    final ch = await chapter(id, 'https://x.test/n/1');
    await service.enqueue(ch);
    await settle();

    // Drop the row, keep the file — a restored backup, or a database
    // rebuilt from a folder someone copied over.
    await db.delete(db.downloads).go();
    await service.reindexStorage();

    final rows = await db.select(db.downloads).get();
    expect(rows, hasLength(1), reason: 'the orphan recovery stopped working');
    expect(rows.single.chapterId, ch);
  });

  test('two chapters with genuinely different files both adopt', () async {
    final id = await novel('https://x.test/n', 'A Novel');
    final a = await chapter(id, 'https://x.test/n/1');
    final b = await chapter(id, 'https://x.test/n/2');
    await service.enqueueMany([a, b]);
    await settle();

    await db.delete(db.downloads).go();
    await service.reindexStorage();

    final rows = await db.select(db.downloads).get();
    expect(rows, hasLength(2));
    expect(rows.map((r) => r.chapterId), containsAll([a, b]));
  });

  group('relocating the files', () {
    test("a migrated download ends up in the new novel folder", () async {
      final oldId = await novel('https://x.test/old', 'Old Copy');
      final oldChapter = await chapter(oldId, 'https://x.test/old/1');
      await service.enqueue(oldChapter);
      await settle();
      final before = (await db.select(db.downloads).getSingle()).localPath!;

      final newId = await novel('https://x.test/new', 'New Copy');
      final newChapter = await chapter(newId, 'https://x.test/new/1');
      await (db.update(db.downloads)
            ..where((t) => t.chapterId.equals(oldChapter)))
          .write(DownloadsCompanion(chapterId: Value(newChapter)));

      final moved = await service.relocateAfterMigration(
        newNovelId: newId,
        oldNovelUrl: 'https://x.test/old',
      );

      expect(moved, 1);
      final after = (await db.select(db.downloads).getSingle()).localPath!;
      expect(
        after,
        isNot(before),
        reason: 'the row still points at the old file',
      );
      expect(File(after).existsSync(), isTrue);
      expect(
        File(before).existsSync(),
        isFalse,
        reason: 'the old file was left behind',
      );
    });

    test('the chapter is still readable afterwards', () async {
      // Moving must preserve the body, not just the path.
      final oldId = await novel('https://x.test/old', 'Old Copy');
      final oldChapter = await chapter(oldId, 'https://x.test/old/1');
      await service.enqueue(oldChapter);
      await settle();
      final before = (await db.select(db.downloads).getSingle()).localPath!;
      final body = File(before).readAsStringSync();

      final newId = await novel('https://x.test/new', 'New Copy');
      final newChapter = await chapter(newId, 'https://x.test/new/1');
      await (db.update(db.downloads)
            ..where((t) => t.chapterId.equals(oldChapter)))
          .write(DownloadsCompanion(chapterId: Value(newChapter)));
      await service.relocateAfterMigration(
        newNovelId: newId,
        oldNovelUrl: 'https://x.test/old',
      );

      final after = (await db.select(db.downloads).getSingle()).localPath!;
      expect(File(after).readAsStringSync(), body);
    });

    test("the target's own existing downloads are left alone", () async {
      // Rewriting files that are already in the right place is pure
      // churn — and on SAF, pure cost.
      final newId = await novel('https://x.test/new', 'New Copy');
      final ownChapter = await chapter(newId, 'https://x.test/new/own');
      await service.enqueue(ownChapter);
      await settle();
      final before = (await db.select(db.downloads).getSingle()).localPath!;

      final moved = await service.relocateAfterMigration(
        newNovelId: newId,
        oldNovelUrl: 'https://x.test/old',
      );

      expect(moved, 0);
      expect((await db.select(db.downloads).getSingle()).localPath, before);
    });

    test('a reindex after relocating changes nothing', () async {
      // The point of moving the files: the layout on disk matches the
      // database again, so the reindex needs no special case at all.
      final oldId = await novel('https://x.test/old', 'Old Copy');
      final oldChapter = await chapter(oldId, 'https://x.test/old/1');
      await service.enqueue(oldChapter);
      await settle();

      final newId = await novel('https://x.test/new', 'New Copy');
      final newChapter = await chapter(newId, 'https://x.test/new/1');
      await (db.update(db.downloads)
            ..where((t) => t.chapterId.equals(oldChapter)))
          .write(DownloadsCompanion(chapterId: Value(newChapter)));
      await (db.update(db.novels)..where((t) => t.id.equals(oldId))).write(
        const NovelsCompanion(inLibrary: Value(false)),
      );
      await service.relocateAfterMigration(
        newNovelId: newId,
        oldNovelUrl: 'https://x.test/old',
      );

      final result = (await service.reindexStorage())!;
      expect(result.removed, 0, reason: 'the reindex pruned a live download');
      expect(result.attached, 0, reason: 'the reindex adopted a stray file');
      final rows = await db.select(db.downloads).get();
      expect(rows, hasLength(1));
      expect(rows.single.chapterId, newChapter);
    });

    test('a missing source file is left alone rather than erased', () async {
      final oldId = await novel('https://x.test/old', 'Old Copy');
      final oldChapter = await chapter(oldId, 'https://x.test/old/1');
      await service.enqueue(oldChapter);
      await settle();
      final before = (await db.select(db.downloads).getSingle()).localPath!;
      File(before).deleteSync();

      final newId = await novel('https://x.test/new', 'New Copy');
      final newChapter = await chapter(newId, 'https://x.test/new/1');
      await (db.update(db.downloads)
            ..where((t) => t.chapterId.equals(oldChapter)))
          .write(DownloadsCompanion(chapterId: Value(newChapter)));

      final moved = await service.relocateAfterMigration(
        newNovelId: newId,
        oldNovelUrl: 'https://x.test/old',
      );
      expect(moved, 0);
      // The row survives; the reader's self-heal is what handles it.
      expect(await db.select(db.downloads).get(), hasLength(1));
    });
  });
}
