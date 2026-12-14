// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// "I could not look" versus "there is nothing there".
//
// The reindex PRUNES download rows whose files it did not find, and
// aborts entirely if the scan throws. So the difference between those
// two answers is the difference between a normal sweep and deleting the
// user's whole download index.
//
// The project's own invariant list already claimed `scan()` throws
// rather than returning empty. It did not: `LocalChapterStore.isReady`
// is unconditionally true, so a root that does not exist reported a
// perfectly readable, empty folder. Restoring a backup made on Android
// wrote an Android `content://` tree URI into a desktop device's
// `storage_root`, and the next reindex deleted every download.

import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:novel/core/database/database.dart';
import 'package:novel/core/plugins/plugin_service.dart';
import 'package:novel/features/downloads/data/chapter_store.dart';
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
  late Directory tmp;

  setUp(() => tmp = Directory.systemTemp.createTempSync('waraq_scan_'));
  tearDown(() {
    if (tmp.existsSync()) tmp.deleteSync(recursive: true);
  });

  group('LocalChapterStore.scan', () {
    test('a root that does not exist THROWS', () async {
      final store = LocalChapterStore(
        Directory('${tmp.path}/definitely-not-here'),
      );
      await expectLater(store.scan(), throwsA(isA<ChapterStoreUnavailable>()));
    });

    test('an Android tree URI restored onto desktop throws', () async {
      // The exact shape of the bug: a backup from a phone carries a
      // `content://` storage_root, which is not a path here.
      final store = LocalChapterStore(
        Directory('content://com.android.externalstorage/tree/primary%3AWaraq'),
      );
      await expectLater(store.scan(), throwsA(isA<ChapterStoreUnavailable>()));
    });

    test('a real root with nothing downloaded yet returns EMPTY', () async {
      // The honest empty case must stay empty — throwing here would make
      // a fresh install look broken.
      final store = LocalChapterStore(tmp);
      expect(await store.scan(), isEmpty);
    });

    test('a real root with a chapters folder still scans', () async {
      Directory('${tmp.path}/chapters').createSync(recursive: true);
      final store = LocalChapterStore(tmp);
      expect(await store.scan(), isEmpty);
    });
  });

  group('the reindex', () {
    test('does NOT prune when the folder became unreadable', () async {
      // The consequence the throw exists to prevent.
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);

      var root = tmp;
      final service = DownloadService(
        db: db,
        plugins: () async => _FakePlugins(),
        storeProvider: () async => LocalChapterStore(root),
        retryBackoff: (_) => Duration.zero,
      );

      final novelId = await db
          .into(db.novels)
          .insert(
            NovelsCompanion.insert(
              sourceId: 'src',
              url: 'https://x.test/n',
              title: 'A Novel',
              inLibrary: const Value(true),
            ),
          );
      final chapterId = await db
          .into(db.chapters)
          .insert(
            ChaptersCompanion.insert(
              novelId: novelId,
              url: 'https://x.test/n/1',
              name: 'Chapter 1',
            ),
          );
      await service.enqueue(chapterId);
      for (var i = 0; i < 200; i++) {
        final pending = await (db.select(
          db.downloads,
        )..where((t) => t.status.isIn(['queued', 'downloading']))).get();
        if (pending.isEmpty) break;
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      expect(await db.select(db.downloads).get(), hasLength(1));

      // The folder goes away — a revoked grant, an unplugged SD card, or
      // a restored backup pointing somewhere that is not here.
      root = Directory('${tmp.path}/gone');

      final result = await service.reindexStorage();
      expect(result, isNull, reason: 'the reindex should have aborted');
      expect(
        await db.select(db.downloads).get(),
        hasLength(1),
        reason: 'an unreadable folder erased the download index',
      );
    });
  });
}
