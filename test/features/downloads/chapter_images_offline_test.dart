// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Chapter images, saved beside the chapter they belong to.
//
// A downloaded chapter used to keep only a URL, so reading it with no
// network showed a placeholder where the author put a map. These tests
// pin the three things that make the files findable and usable:
//
//   * they land in the novel's own folder, named by the SAME function
//     that names the chapter folder — if those two ever disagree, images
//     end up in a directory nothing looks in;
//   * the name is derived from the URL, so the reader finds the file from
//     the marker in the .txt with no index to fall out of sync;
//   * turning the setting off means no files AND no requests.

import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'package:novel/core/database/database.dart';
import 'package:novel/core/plugins/plugin_service.dart';
import 'package:novel/core/settings/app_settings_service.dart';
import 'package:novel/features/downloads/data/chapter_store.dart';
import 'package:novel/features/downloads/data/download_service.dart';
import 'package:novel/features/downloads/data/local_chapter_store.dart';

const _imageUrl = 'https://x.test/art/map.png';
const _bytes = [1, 2, 3, 4, 5];
const _novelUrl = 'https://x.test/novel';
const _novelTitle = 'A Novel';

class _FakePlugins implements PluginService {
  @override
  Future<Map<String, dynamic>> getChapter(String sourceId, String url) async =>
      {
        'html': '<p>Before</p><img src="IMG" alt="A map"><p>After</p>'
            .replaceAll('IMG', _imageUrl),
      };

  @override
  dynamic noSuchMethod(Invocation i) => throw UnimplementedError('NO_IMPL');
}

void main() {
  late AppDatabase db;
  late Directory tmp;
  late List<String> requested;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    tmp = Directory.systemTemp.createTempSync('waraq_chapimg_');
    requested = [];
  });
  tearDown(() async {
    await db.close();
    if (tmp.existsSync()) tmp.deleteSync(recursive: true);
  });

  DownloadService build({required bool saveImages}) {
    final settings = AppSettingsService(db);
    settings.setDownloadChapterImages(saveImages);
    return DownloadService(
      db: db,
      plugins: () async => _FakePlugins(),
      storeProvider: () async => LocalChapterStore(tmp),
      settings: settings,
      retryBackoff: (_) => Duration.zero,
      fetchImageBytes: (url) async {
        requested.add(url);
        return _bytes;
      },
    );
  }

  Future<int> seed() async {
    final novelId = await db
        .into(db.novels)
        .insert(
          NovelsCompanion.insert(
            sourceId: 'src',
            url: _novelUrl,
            title: _novelTitle,
            inLibrary: const Value(true),
          ),
        );
    return db
        .into(db.chapters)
        .insert(
          ChaptersCompanion.insert(
            novelId: novelId,
            url: 'https://x.test/novel/1',
            name: 'Chapter 1',
          ),
        );
  }

  Future<void> settle() async {
    for (var i = 0; i < 300; i++) {
      final pending = await (db.select(
        db.downloads,
      )..where((t) => t.status.isIn(['queued', 'downloading']))).get();
      if (pending.isEmpty) return;
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    fail('the queue never drained');
  }

  List<String> segs() => chapterImageSegments(
    sourceId: 'src',
    novelUrl: _novelUrl,
    novelTitle: _novelTitle,
    imageUrl: _imageUrl,
  );

  File expectedFile() => File(p.joinAll([tmp.path, ...segs()]));

  group('with the setting on', () {
    test('the image is saved beside the chapter', () async {
      final chapterId = await seed();
      await build(saveImages: true).enqueue(chapterId);
      await settle();

      final file = expectedFile();
      expect(file.existsSync(), isTrue, reason: 'no image at ' + file.path);
      expect(file.readAsBytesSync(), _bytes);
      expect(requested, [_imageUrl]);
    });

    test('it sits inside the chapter directory, not a parallel one', () async {
      // The bug this exists for: the first version built the path from
      // `novelFolderName` alone, so images went to `<root>/<novel>/images`
      // while chapters live at `<root>/chapters/<source>/<novel>/`. The
      // test passed anyway, because the write and the read shared the
      // same wrong helper — it proved the code agreed with itself.
      //
      // So this compares against the directory the STORE actually wrote a
      // chapter into, not against the helper under test.
      final chapterId = await seed();
      await build(saveImages: true).enqueue(chapterId);
      await settle();

      final row = await (db.select(
        db.downloads,
      )..where((t) => t.chapterId.equals(chapterId))).getSingle();
      final chapterDir = File(row.localPath!).parent.path;

      expect(expectedFile().parent.path, p.join(chapterDir, 'images'));
    });

    test('a .nomedia keeps them out of the gallery', () async {
      final chapterId = await seed();
      await build(saveImages: true).enqueue(chapterId);
      await settle();
      expect(
        File(p.join(expectedFile().parent.path, '.nomedia')).existsSync(),
        isTrue,
      );
    });

    test('the chapter text still downloads, marker intact', () async {
      final chapterId = await seed();
      await build(saveImages: true).enqueue(chapterId);
      await settle();

      final row = await (db.select(
        db.downloads,
      )..where((t) => t.chapterId.equals(chapterId))).getSingle();
      expect(row.status, 'done');
      final text = File(row.localPath!).readAsStringSync();
      expect(text, contains('![A map](' + _imageUrl + ')'));
      expect(text, contains('Before'));
    });
  });

  group('with the setting off', () {
    test('no file is written and no request is made', () async {
      final chapterId = await seed();
      await build(saveImages: false).enqueue(chapterId);
      await settle();

      expect(expectedFile().existsSync(), isFalse);
      expect(
        requested,
        isEmpty,
        reason: 'the setting must stop the request, not just the write',
      );
    });

    test('the chapter itself still downloads', () async {
      final chapterId = await seed();
      await build(saveImages: false).enqueue(chapterId);
      await settle();
      final row = await (db.select(
        db.downloads,
      )..where((t) => t.chapterId.equals(chapterId))).getSingle();
      expect(row.status, 'done');
    });
  });

  group('reading it back', () {
    test('the store returns the bytes for the same URL', () async {
      final chapterId = await seed();
      await build(saveImages: true).enqueue(chapterId);
      await settle();

      // Exactly what the reader does: ask by segments, not by locator,
      // because a locator is backend-shaped and the reader has none.
      final bytes = await LocalChapterStore(tmp).readAuxFile(segs());
      expect(bytes, _bytes);
    });

    test('an image that was never saved reads back null, not an error', () {
      expect(
        LocalChapterStore(tmp).readAuxFile(
          chapterImageSegments(
            sourceId: 'src',
            novelUrl: _novelUrl,
            novelTitle: _novelTitle,
            imageUrl: 'https://x.test/never-saved.png',
          ),
        ),
        completion(isNull),
      );
    });
  });

  // ── Deleting the chapter must reclaim its images ───────────────────
  //
  // The files are content-addressed, so one illustration can be SHARED by
  // several chapters. That is why deleting a chapter cannot simply delete
  // every image its text mentions — and why, before the ownership index,
  // it deleted none of them and the folder grew forever.
  group('removing a download', () {
    Future<int> seedSecondChapter() async {
      final novel = await db.select(db.novels).getSingle();
      return db
          .into(db.chapters)
          .insert(
            ChaptersCompanion.insert(
              novelId: novel.id,
              url: 'https://x.test/novel/2',
              name: 'Chapter 2',
            ),
          );
    }

    test('an image only this chapter used is deleted with it', () async {
      final chapterId = await seed();
      final svc = build(saveImages: true);
      await svc.enqueue(chapterId);
      await settle();
      expect(expectedFile().existsSync(), isTrue, reason: 'nothing to delete');

      await svc.remove(chapterId);

      expect(
        expectedFile().existsSync(),
        isFalse,
        reason: 'the image outlived the chapter that owned it',
      );
    });

    test('an image another chapter still uses is KEPT', () async {
      // Both chapters reference the same URL, so both resolve to the same
      // content-addressed file. Removing one must not blind the other.
      final first = await seed();
      final second = await seedSecondChapter();
      final svc = build(saveImages: true);
      await svc.enqueue(first);
      await settle();
      await svc.enqueue(second);
      await settle();

      await svc.remove(first);

      expect(
        expectedFile().existsSync(),
        isTrue,
        reason: 'chapter 2 still shows this image',
      );

      // ...and once the last owner goes, so does the file.
      await svc.remove(second);
      expect(expectedFile().existsSync(), isFalse);
    });

    test(
      'the index itself is cleaned up, not left holding dead keys',
      () async {
        final chapterId = await seed();
        final svc = build(saveImages: true);
        await svc.enqueue(chapterId);
        await settle();

        final indexFile = File(
          p.joinAll([
            tmp.path,
            ...chapterImageIndexSegments(
              sourceId: 'src',
              novelUrl: _novelUrl,
              novelTitle: _novelTitle,
            ),
          ]),
        );
        expect(indexFile.existsSync(), isTrue, reason: 'no ownership recorded');
        expect(
          decodeChapterImageIndex(indexFile.readAsStringSync()),
          isNotEmpty,
        );

        await svc.remove(chapterId);

        expect(
          decodeChapterImageIndex(indexFile.readAsStringSync()),
          isEmpty,
          reason: 'the index kept a key whose file is gone',
        );
      },
    );

    test(
      'a damaged index keeps the images rather than deleting blindly',
      () async {
        final chapterId = await seed();
        final svc = build(saveImages: true);
        await svc.enqueue(chapterId);
        await settle();

        File(
          p.joinAll([
            tmp.path,
            ...chapterImageIndexSegments(
              sourceId: 'src',
              novelUrl: _novelUrl,
              novelTitle: _novelTitle,
            ),
          ]),
        ).writeAsStringSync('{ this is not json');

        await svc.remove(chapterId);

        // Unknown ownership must read as "someone might need this".
        expect(expectedFile().existsSync(), isTrue);
      },
    );
  });
}
