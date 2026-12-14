// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Reading your own files, with no extension installed.
//
// The point of the feature is that a folder of `.txt` files becomes a
// readable novel. The points of FAILURE are all about respecting a
// folder the user manages by hand: getting chapter order wrong, losing
// reading progress when they rename something, duplicating the library
// on every automatic sweep, and — the serious one — deleting files that
// are the user's only copy.

import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'package:drift/drift.dart' show OrderingTerm, TableUpdateQuery, Value;
import 'package:novel/core/covers/cover_storage_service.dart';
import 'package:novel/core/database/database.dart';
import 'package:novel/features/downloads/data/local_chapter_store.dart';
import 'package:novel/core/plugins/plugin_filters_schema.dart';
import 'package:novel/core/plugins/plugin_service.dart';
import 'package:novel/core/settings/app_settings_service.dart';
import 'package:novel/features/downloads/data/download_service.dart';
import 'package:novel/features/local_source/data/local_library_service.dart';

void main() {
  late AppDatabase db;
  late Directory root;
  late LocalLibraryService service;

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    root = await Directory.systemTemp.createTemp('waraq_local');
    service = LocalLibraryService(db: db, store: LocalChapterStore(root));
  });

  tearDown(() async {
    await db.close();
    if (root.existsSync()) root.deleteSync(recursive: true);
  });

  /// Creates `local/<title>/` with the given file names.
  Directory novelFolder(String title, List<String> files) {
    final dir = Directory(p.join(root.path, kLocalDirName, title))
      ..createSync(recursive: true);
    for (final f in files) {
      File(p.join(dir.path, f)).writeAsStringSync('Body of $f');
    }
    return dir;
  }

  Future<List<ChapterEntity>> chaptersOf(int novelId) => (db.select(
    db.chapters,
  )..orderBy([(t) => OrderingTerm.asc(t.sourceOrder)])).get();

  group('importing', () {
    test('a folder of .txt files becomes a readable novel', () async {
      novelFolder('The Iron Vow', ['01 - The Forge.txt', '02 - Sparks.txt']);

      final result = await service.scan();

      expect(result.novels, 1);
      expect(result.chapters, 2);
      final novel = await (db.select(db.novels)).getSingle();
      expect(novel.title, 'The Iron Vow');
      expect(novel.sourceId, kLocalSourceId);
      // In the library, or it would be imported and then invisible.
      expect(novel.inLibrary, isTrue);

      // Every chapter is linked to its file as a completed download, so
      // the reader loads it from disk and never asks for a plugin that
      // does not exist.
      final downloads = await db.select(db.downloads).get();
      expect(downloads, hasLength(2));
      expect(downloads.every((d) => d.status == 'done'), isTrue);
      expect(downloads.every((d) => File(d.localPath!).existsSync()), isTrue);
    });

    test('chapter names drop the ordering prefix', () async {
      novelFolder('N', ['01 - The Forge.txt', '02. Sparks.txt']);
      await service.scan();
      final novel = await (db.select(db.novels)).getSingle();
      expect((await chaptersOf(novel.id)).map((c) => c.name), [
        'The Forge',
        'Sparks',
      ]);
    });

    test('chapters sort naturally, not alphabetically', () async {
      // A plain string sort puts 10 before 2 — the difference between a
      // readable novel and a shuffled one.
      novelFolder('N', ['2.txt', '10.txt', '1.txt']);
      await service.scan();
      final novel = await (db.select(db.novels)).getSingle();
      expect((await chaptersOf(novel.id)).map((c) => c.name), ['1', '2', '10']);
    });

    test('unsupported files and dot-files are ignored', () async {
      novelFolder('N', [
        'chapter.txt',
        'notes.md',
        'cover.jpg',
        '.hidden.txt',
        'archive.epub',
      ]);
      await service.scan();
      final novel = await (db.select(db.novels)).getSingle();
      // .txt and .md are prose; the rest are not chapters.
      expect(await chaptersOf(novel.id), hasLength(2));
    });

    test('a folder with no readable chapters is skipped entirely', () async {
      // Better than an empty library entry the user then has to work out
      // how to remove.
      novelFolder('Just Pictures', ['cover.jpg', 'art.png']);
      expect((await service.scan()).novels, 0);
      expect(await db.select(db.novels).get(), isEmpty);
    });

    test('dot-folders are skipped', () async {
      novelFolder('.thumbnails', ['x.txt']);
      expect((await service.scan()).novels, 0);
    });

    test(
      'details.json fills in metadata, and a broken one costs only that',
      () async {
        final dir = novelFolder('N', ['1.txt']);
        File(p.join(dir.path, 'details.json')).writeAsStringSync(
          '{"author":"A. Writer","description":"A tale.","status":"Completed"}',
        );
        await service.scan();
        var novel = await (db.select(db.novels)).getSingle();
        expect(novel.author, 'A. Writer');
        expect(novel.status, 'Completed');

        File(p.join(dir.path, 'details.json')).writeAsStringSync('{ broken');
        await service.scan();
        novel = await (db.select(db.novels)).getSingle();
        // The novel still imports; only the metadata is lost.
        expect(await db.select(db.novels).get(), hasLength(1));
        expect(await chaptersOf(novel.id), hasLength(1));
      },
    );
  });

  group('cover and metadata, like Mihon', () {
    /// A 1x1 PNG — real bytes, so this exercises the actual image path
    /// rather than a string pretending to be one.
    final pngBytes = base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
    );

    test('any cover.* image is picked up, not just cover.jpg', () async {
      // Mihon matches on the base name and checks it is really an image;
      // insisting on `cover.jpg` exactly would reject the perfectly
      // reasonable `Cover.png` someone actually has.
      for (final name in ['cover.png', 'Cover.JPG', 'cover.webp']) {
        final db2 = AppDatabase.forTesting(NativeDatabase.memory());
        addTearDown(db2.close);
        final root2 = await Directory.systemTemp.createTemp('waraq_cov');
        addTearDown(() {
          if (root2.existsSync()) root2.deleteSync(recursive: true);
        });
        final dir = Directory(p.join(root2.path, kLocalDirName, 'N'))
          ..createSync(recursive: true);
        File(p.join(dir.path, '1.txt')).writeAsStringSync('body');
        File(p.join(dir.path, name)).writeAsBytesSync(pngBytes);

        final covers = _RecordingCovers();
        await LocalLibraryService(
          db: db2,
          store: LocalChapterStore(root2),
          covers: covers,
        ).scan();

        expect(covers.saved, hasLength(1), reason: name);
        expect(covers.saved.values.single, pngBytes, reason: name);
      }
    });

    test('a folder with no cover simply has none', () async {
      novelFolder('N', ['1.txt']);
      final covers = _RecordingCovers();
      await LocalLibraryService(
        db: db,
        store: LocalChapterStore(root),
        covers: covers,
      ).scan();
      expect(covers.saved, isEmpty);
    });

    test('the cover is not re-read on every sweep', () async {
      // This runs hourly; re-decoding an image for no reason is waste.
      final dir = novelFolder('N', ['1.txt']);
      File(p.join(dir.path, 'cover.png')).writeAsBytesSync(pngBytes);
      final covers = _RecordingCovers();
      final svc = LocalLibraryService(
        db: db,
        store: LocalChapterStore(root),
        covers: covers,
      );

      await svc.scan();
      await svc.scan();
      await svc.scan();

      expect(covers.saveCalls, 1);
    });

    test('artist and genres come through details.json', () async {
      final dir = novelFolder('N', ['1.txt']);
      File(p.join(dir.path, 'details.json')).writeAsStringSync(
        '{"author":"A","artist":"B","genres":["Fantasy","Action"]}',
      );
      await service.scan();
      final novel = await (db.select(db.novels)).getSingle();
      expect(novel.author, 'A');
      expect(novel.artist, 'B');
      expect(novel.genres, contains('Fantasy'));
      expect(novel.genres, contains('Action'));
    });

    test('genres accept a comma-separated string too', () async {
      // A hand-written file will use whichever form felt natural.
      final dir = novelFolder('N', ['1.txt']);
      File(
        p.join(dir.path, 'details.json'),
      ).writeAsStringSync('{"genre":"Fantasy, Action"}');
      await service.scan();
      final novel = await (db.select(db.novels)).getSingle();
      expect(novel.genres, contains('Fantasy'));
      expect(novel.genres, contains('Action'));
    });
  });

  group('rescanning', () {
    test('is idempotent — no duplicate novels or chapters', () async {
      // This runs automatically, so a duplicate per sweep would make the
      // library unusable within a day.
      novelFolder('N', ['1.txt', '2.txt']);
      await service.scan();
      await service.scan();
      await service.scan();

      expect(await db.select(db.novels).get(), hasLength(1));
      expect(await db.select(db.chapters).get(), hasLength(2));
      expect(await db.select(db.downloads).get(), hasLength(2));
    });

    test('reading progress survives a rescan', () async {
      novelFolder('N', ['1.txt', '2.txt']);
      await service.scan();
      final chapters = await db.select(db.chapters).get();
      await (db.update(
        db.chapters,
      )..where((t) => t.id.equals(chapters.first.id))).write(
        const ChaptersCompanion(
          isRead: Value(true),
          scrollPosition: Value(0.4),
        ),
      );

      await service.scan();

      final after = await (db.select(
        db.chapters,
      )..where((t) => t.id.equals(chapters.first.id))).getSingle();
      expect(after.isRead, isTrue);
      expect(after.scrollPosition, 0.4);
    });

    test('a rescan that finds nothing new writes no download rows', () async {
      // The sweep runs on every return to the app. It used to upsert every
      // link every time — a round trip per file, and a wake-up for every
      // query watching downloads — when nothing had changed.
      novelFolder('N', ['1.txt', '2.txt', '3.txt']);
      await service.scan();

      final writes = <Object>[];
      final sub = db
          .tableUpdates(TableUpdateQuery.onTable(db.downloads))
          .listen(writes.add);
      addTearDown(sub.cancel);
      await service.scan();
      await pumpEventQueue();

      expect(writes, isEmpty);
    });

    test('a link that went missing is put back', () async {
      novelFolder('N', ['1.txt', '2.txt']);
      await service.scan();
      final first = (await db.select(db.downloads).get()).first;
      await (db.delete(db.downloads)..where((t) => t.id.equals(first.id))).go();

      await service.scan();

      expect(await db.select(db.downloads).get(), hasLength(2));
    });

    test('the automatic sweep walks the folder at most every '
        '${kLocalRescanInterval.inMinutes} minutes', () async {
      var now = DateTime(2026, 1, 1, 12);
      final throttled = LocalLibraryService(
        db: db,
        store: LocalChapterStore(root),
        clock: () => now,
      );
      novelFolder('First', ['1.txt']);
      expect((await throttled.scanIfStale()).novels, 1);

      // Back in the app a minute later, with a new folder added.
      novelFolder('Second', ['1.txt']);
      now = now.add(const Duration(minutes: 1));
      expect((await throttled.scanIfStale()).novels, 0);
      expect(await db.select(db.novels).get(), hasLength(1));

      // The Scan button is never throttled...
      expect((await throttled.scan()).novels, 2);

      // ...and the sweep runs again once the interval has passed.
      now = now.add(kLocalRescanInterval);
      expect((await throttled.scanIfStale()).novels, 2);
    });

    test(
      'adding a chapter file picks it up without touching the rest',
      () async {
        final dir = novelFolder('N', ['1.txt']);
        await service.scan();
        File(p.join(dir.path, '2.txt')).writeAsStringSync('New chapter');

        final result = await service.scan();

        expect(result.chapters, 2);
        expect(await db.select(db.chapters).get(), hasLength(2));
        expect(await db.select(db.novels).get(), hasLength(1));
      },
    );
  });

  group('user files are never deleted', () {
    // The serious failure mode. These files are the user's ONLY copy —
    // they put them there by hand — so every path that deletes a
    // download has to leave a local novel alone.
    late DownloadService downloads;

    setUp(() {
      downloads = DownloadService(
        db: db,
        plugins: () async => _NoPlugins(),
        storeProvider: () async => LocalChapterStore(root),
        retryBackoff: (_) => Duration.zero,
      );
    });

    test('the auto-delete window skips local novels entirely', () async {
      novelFolder('N', ['1.txt', '2.txt', '3.txt']);
      await service.scan();
      await AppSettingsService(db).setKeepReadChapters(0);
      final chapters = await db.select(db.chapters).get();
      await (db.update(
        db.chapters,
      )).write(const ChaptersCompanion(isRead: Value(true)));

      final removed = await downloads.pruneReadDownloads(
        novelId: chapters.first.novelId,
        currentChapterId: chapters.last.id,
      );

      expect(removed, 0, reason: 'auto-delete touched user files');
      expect(await db.select(db.downloads).get(), hasLength(3));
      for (final d in await db.select(db.downloads).get()) {
        expect(File(d.localPath!).existsSync(), isTrue);
      }
    });

    test('removing a download leaves the file on disk', () async {
      novelFolder('N', ['1.txt']);
      await service.scan();
      final row = await (db.select(db.downloads)).getSingle();
      final path = row.localPath!;

      await downloads.remove(row.chapterId);

      // The row goes; the file — which the user owns — stays.
      expect(await db.select(db.downloads).get(), isEmpty);
      expect(
        File(path).existsSync(),
        isTrue,
        reason: 'deleted a file the user put there',
      );
    });

    test('the download reindex never unlinks a local novel', () async {
      // Local files live under `local/`, not `chapters/`, so the scan
      // never sees them — without a guard every one would look like a
      // vanished file and be pruned on the next automatic sweep.
      novelFolder('N', ['1.txt', '2.txt']);
      await service.scan();
      expect(await db.select(db.downloads).get(), hasLength(2));

      final result = await downloads.reindexStorage();

      expect(result!.removed, 0, reason: 'reindex unlinked local chapters');
      expect(await db.select(db.downloads).get(), hasLength(2));
    });
  });

  group('nothing to import', () {
    test('no local folder at all is not an error', () async {
      expect(await service.scan(), emptyLocalScan);
      expect(await db.select(db.novels).get(), isEmpty);
    });
  });
}

/// A plugin service that must never be called — a local novel is read
/// entirely from disk, so any call here is itself the bug.
class _NoPlugins implements PluginService {
  @override
  Future<Map<String, dynamic>> getChapter(String a, String b) async =>
      throw StateError('a local chapter must never hit a plugin');

  @override
  Future<Map<String, dynamic>> getNovelDetails(String a, String b) async =>
      throw UnimplementedError();

  @override
  Future<List<Map<String, dynamic>>> getPopular(
    String a,
    int b, {
    Map<String, dynamic>? filters,
  }) async => throw UnimplementedError();

  @override
  Future<List<Map<String, dynamic>>> getLatest(
    String a,
    int b, {
    Map<String, dynamic>? filters,
  }) async => throw UnimplementedError();

  @override
  Future<List<Map<String, dynamic>>> search(
    String a,
    String b,
    int c, {
    Map<String, dynamic>? filters,
  }) async => throw UnimplementedError();

  @override
  void disposePool() {}

  @override
  void dispose() {}

  @override
  Future<List<FilterSchema>> getFilters(String pluginId) async => const [];

  @override
  Future<String?> getBaseUrl(String pluginId) async => null;

  @override
  Future<void> warmUp(String pluginId) async {}
}

/// Records what would have been written, so cover handling is testable
/// without `path_provider` or touching a real cover directory.
class _RecordingCovers implements CoverStorageService {
  final Map<int, List<int>> saved = {};
  int saveCalls = 0;

  @override
  Future<void> saveCoverBytes({
    required int novelId,
    required List<int>? bytes,
  }) async {
    saveCalls++;
    if (bytes != null) saved[novelId] = bytes;
  }

  @override
  bool hasCover(int novelId) => saved.containsKey(novelId);

  @override
  noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
