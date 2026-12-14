// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Unit tests for DownloadService — covers enqueue, the worker loop,
// cancel, retry, remove, plus the watchStatuses stream.
//
// All Drift work runs against an in-memory NativeDatabase and a fake
// PluginService.getChapter — no real network or path_provider.

import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart' show OrderingTerm, Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'package:novel/core/database/database.dart';

import '../../support/fake_chapter_store.dart';
import 'package:novel/core/settings/app_settings_service.dart';
import 'package:novel/core/plugins/plugin_filters_schema.dart';
import 'package:novel/core/plugins/plugin_service.dart';
import 'package:novel/features/downloads/data/download_service.dart';
import 'package:novel/features/downloads/data/chapter_store.dart';
import 'package:novel/features/downloads/data/local_chapter_store.dart';

class _FakePlugins implements PluginService {
  _FakePlugins({this.chapter, this.throwError});

  final Map<String, dynamic>? chapter;
  final Object? throwError;

  @override
  Future<Map<String, dynamic>> getChapter(
    String pluginId,
    String chapterUrl,
  ) async {
    if (throwError != null) throw throwError!;
    return chapter ??
        const {
          'paragraphs': <String>['hello'],
        };
  }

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

/// Seeds one novel + N chapters and returns their ids.
Future<({int novelId, List<int> chapterIds})> _seed(
  AppDatabase db, {
  int chapterCount = 3,
}) async {
  final novelId = await db
      .into(db.novels)
      .insert(
        NovelsCompanion.insert(
          sourceId: 'fake_plugin',
          url: 'https://example.test/novel/abc',
          title: 'Test Novel',
        ),
      );
  final chapterIds = <int>[];
  for (var i = 0; i < chapterCount; i++) {
    final id = await db
        .into(db.chapters)
        .insert(
          ChaptersCompanion.insert(
            novelId: novelId,
            url: 'https://example.test/ch$i',
            name: 'Chapter ${i + 1}',
          ),
        );
    chapterIds.add(id);
  }
  return (novelId: novelId, chapterIds: chapterIds);
}

/// Seeds a novel belonging to [sourceId] plus N chapters.
Future<List<int>> _seedSource(
  AppDatabase db,
  String sourceId, {
  int chapterCount = 2,
}) async {
  final novelId = await db
      .into(db.novels)
      .insert(
        NovelsCompanion.insert(
          sourceId: sourceId,
          url: 'https://$sourceId.test/novel',
          title: 'Novel from $sourceId',
        ),
      );
  final ids = <int>[];
  for (var i = 0; i < chapterCount; i++) {
    ids.add(
      await db
          .into(db.chapters)
          .insert(
            ChaptersCompanion.insert(
              novelId: novelId,
              url: 'https://$sourceId.test/ch$i',
              name: 'Chapter ${i + 1}',
            ),
          ),
    );
  }
  return ids;
}

({AppDatabase db, DownloadService svc, Directory tmp}) _make({
  PluginService? plugins,
}) {
  final db = AppDatabase.forTesting(NativeDatabase.memory());
  final tmp = Directory.systemTemp.createTempSync('novel_dl_svc_test_');
  addTearDown(() async {
    await db.close();
    if (tmp.existsSync()) tmp.deleteSync(recursive: true);
  });
  final svc = DownloadService(
    db: db,
    plugins: () async => plugins ?? _FakePlugins(),
    storeProvider: () async => LocalChapterStore(tmp),
    // Collapse the retry backoff: the production schedule really sleeps
    // 2s then 4s, which would make every failure test a 6-second test.
    retryBackoff: (_) => Duration.zero,
  );
  return (db: db, svc: svc, tmp: tmp);
}

/// Wait until the in-memory worker has finished every queued/in-flight
/// row. Polls a Drift query rather than sleeping for a fixed period,
/// so the test stays fast on healthy systems and only times out when
/// truly stuck.
Future<void> _waitForWorkerIdle(AppDatabase db, {Duration? timeout}) async {
  final deadline = DateTime.now().add(timeout ?? const Duration(seconds: 5));
  while (DateTime.now().isBefore(deadline)) {
    final pending = await (db.select(
      db.downloads,
    )..where((t) => t.status.isIn(const ['queued', 'downloading']))).get();
    if (pending.isEmpty) return;
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
  throw TimeoutException('Download worker never went idle');
}

/// Polls [condition] until it holds, or fails the test after 5 s.
Future<void> _until(FutureOr<bool> Function() condition) async {
  final deadline = DateTime.now().add(const Duration(seconds: 5));
  while (!await condition()) {
    if (DateTime.now().isAfter(deadline)) {
      throw TimeoutException('condition never held');
    }
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
}

Future<String?> _status(AppDatabase db, int chapterId) async =>
    (await (db.select(
      db.downloads,
    )..where((t) => t.chapterId.equals(chapterId))).getSingleOrNull())?.status;

void main() {
  group('DownloadService.enqueue', () {
    test('inserts a queued row + the worker flips it to done', () async {
      final (:db, :svc, tmp: _) = _make();
      final seeded = await _seed(db);
      await svc.enqueue(seeded.chapterIds.first);
      await _waitForWorkerIdle(db);

      final row = await (db.select(
        db.downloads,
      )..where((t) => t.chapterId.equals(seeded.chapterIds.first))).getSingle();
      expect(row.status, 'done');
      expect(row.localPath, isNotNull);
      expect(File(row.localPath!).existsSync(), isTrue);
    });

    test('re-enqueueing a done row resets it to queued', () async {
      final (:db, :svc, tmp: _) = _make();
      final seeded = await _seed(db);
      await svc.enqueue(seeded.chapterIds.first);
      await _waitForWorkerIdle(db);

      await svc.enqueue(seeded.chapterIds.first);
      // The worker should fire again immediately.
      await _waitForWorkerIdle(db);
      final row = await (db.select(
        db.downloads,
      )..where((t) => t.chapterId.equals(seeded.chapterIds.first))).getSingle();
      expect(row.status, 'done');
    });
  });

  group('DownloadService.enqueueMany', () {
    test('enqueues each id and the worker processes them serially', () async {
      final (:db, :svc, tmp: _) = _make();
      final seeded = await _seed(db, chapterCount: 4);
      await svc.enqueueMany(seeded.chapterIds);
      await _waitForWorkerIdle(db);

      final rows = await db.select(db.downloads).get();
      expect(rows, hasLength(4));
      expect(rows.every((r) => r.status == 'done'), isTrue);
    });

    test('empty iterable is a no-op', () async {
      final (:db, :svc, tmp: _) = _make();
      await svc.enqueueMany(const <int>[]);
      final rows = await db.select(db.downloads).get();
      expect(rows, isEmpty);
    });
  });

  group('DownloadService worker failure', () {
    test('plugin throw → row ends in `failed` with error captured', () async {
      final plugins = _FakePlugins(throwError: Exception('network down'));
      final (:db, :svc, tmp: _) = _make(plugins: plugins);
      final seeded = await _seed(db);
      await svc.enqueue(seeded.chapterIds.first);
      await _waitForWorkerIdle(db);

      final row = await (db.select(
        db.downloads,
      )..where((t) => t.chapterId.equals(seeded.chapterIds.first))).getSingle();
      expect(row.status, 'failed');
      expect(row.error, contains('network down'));
      expect(row.attempts, 1);
    });

    test('retry on a failed row flips it back to queued then done', () async {
      var shouldThrow = true;
      final plugins = _FlakyPlugins(() => shouldThrow);
      final (:db, :svc, tmp: _) = _make(plugins: plugins);
      final seeded = await _seed(db);
      await svc.enqueue(seeded.chapterIds.first);
      await _waitForWorkerIdle(db);

      shouldThrow = false;
      await svc.retry(seeded.chapterIds.first);
      await _waitForWorkerIdle(db);
      final row = await (db.select(
        db.downloads,
      )..where((t) => t.chapterId.equals(seeded.chapterIds.first))).getSingle();
      expect(row.status, 'done');
    });
  });

  group('DownloadService.cancel + remove', () {
    test('cancel on a queued/done row flips status to cancelled', () async {
      final (:db, :svc, tmp: _) = _make();
      final seeded = await _seed(db);
      await svc.enqueue(seeded.chapterIds.first);
      await _waitForWorkerIdle(db);

      await svc.cancel(seeded.chapterIds.first);
      final row = await (db.select(
        db.downloads,
      )..where((t) => t.chapterId.equals(seeded.chapterIds.first))).getSingle();
      expect(row.status, 'cancelled');
      // File for the done row was deleted as part of cancel.
      if (row.localPath != null) {
        expect(File(row.localPath!).existsSync(), isFalse);
      }
    });

    test('remove deletes the row AND the file', () async {
      final (:db, :svc, tmp: _) = _make();
      final seeded = await _seed(db);
      await svc.enqueue(seeded.chapterIds.first);
      await _waitForWorkerIdle(db);
      final row = await (db.select(
        db.downloads,
      )..where((t) => t.chapterId.equals(seeded.chapterIds.first))).getSingle();
      final path = row.localPath!;
      expect(File(path).existsSync(), isTrue);

      await svc.remove(seeded.chapterIds.first);
      final rows = await db.select(db.downloads).get();
      expect(rows, isEmpty);
      expect(File(path).existsSync(), isFalse);
    });
  });

  group('DownloadService.pause + resume', () {
    test(
      'a paused row is skipped by the worker, and keeps its place',
      () async {
        final (:db, :svc, tmp: _) = _make();
        final seeded = await _seed(db);
        final target = seeded.chapterIds.first;

        // Queue it, then set it aside BEFORE the worker reaches it.
        await db
            .into(db.downloads)
            .insert(
              DownloadsCompanion.insert(
                chapterId: target,
                status: DownloadStatus.queued.key,
              ),
            );
        await svc.pause(target);

        var row = await (db.select(
          db.downloads,
        )..where((t) => t.chapterId.equals(target))).getSingle();
        expect(row.status, 'paused');

        // The worker only ever asks for `queued`, so a drain must leave
        // this row exactly where it was rather than downloading it.
        await svc.enqueue(seeded.chapterIds.last);
        await _waitForWorkerIdle(db);

        row = await (db.select(
          db.downloads,
        )..where((t) => t.chapterId.equals(target))).getSingle();
        expect(row.status, 'paused', reason: 'the worker took a paused row');
        expect(row.localPath, isNull);
      },
    );

    test('resume puts it back in line and it downloads', () async {
      final (:db, :svc, tmp: _) = _make();
      final seeded = await _seed(db);
      final target = seeded.chapterIds.first;

      await db
          .into(db.downloads)
          .insert(
            DownloadsCompanion.insert(
              chapterId: target,
              status: DownloadStatus.paused.key,
            ),
          );

      await svc.resume(target);
      await _waitForWorkerIdle(db);

      final row = await (db.select(
        db.downloads,
      )..where((t) => t.chapterId.equals(target))).getSingle();
      expect(row.status, 'done');
      expect(row.localPath, isNotNull);
    });

    test('pausing a finished download does nothing', () async {
      // There is no way back from `paused` for a row that already has its
      // file, so offering it would strand the download in a state the
      // user did not ask for.
      final (:db, :svc, tmp: _) = _make();
      final seeded = await _seed(db);
      final target = seeded.chapterIds.first;
      await svc.enqueue(target);
      await _waitForWorkerIdle(db);

      await svc.pause(target);

      final row = await (db.select(
        db.downloads,
      )..where((t) => t.chapterId.equals(target))).getSingle();
      expect(row.status, 'done');
    });

    test(
      'pause + resume while a chapter is being fetched keeps its file',
      () async {
        // The data-loss bug. Pause cannot abort a fetch already running
        // in the plugin worker, and Resume put the row back to `queued`
        // while it ran — so a puller freed by another chapter claimed it
        // AGAIN. Both attempts wrote the same file, one committed `done`,
        // and the other's failed commit deleted the file the first had
        // just committed: the row said downloaded and there was no file.
        // Pause-all then Resume-all during a bulk download did it.
        final plugins = _GatedPlugins();
        final (:db, :svc, tmp: _) = _make(plugins: plugins);
        final seeded = await _seed(db, chapterCount: 2);
        final target = seeded.chapterIds.first;
        final other = seeded.chapterIds.last;
        plugins.gate('https://example.test/ch0');
        plugins.gate('https://example.test/ch1');

        await svc.enqueueMany([target, other]);
        await _until(() => plugins.calls.length == 2);

        await svc.pause(target);
        await svc.resume(target);

        // The other chapter finishes and frees its puller while the
        // target's first fetch is still out.
        plugins.release('https://example.test/ch1');
        await _until(() async => (await _status(db, other)) == 'done');
        await Future<void>.delayed(const Duration(milliseconds: 100));

        plugins.release('https://example.test/ch0');
        await _waitForWorkerIdle(db);

        final row = await (db.select(
          db.downloads,
        )..where((t) => t.chapterId.equals(target))).getSingle();
        expect(row.status, 'done');
        expect(
          File(row.localPath!).existsSync(),
          isTrue,
          reason: 'the row says downloaded but its file was deleted',
        );
        expect(
          plugins.calls.where((u) => u.endsWith('/ch0')),
          hasLength(1),
          reason: 'the resumed row must not start a second fetch',
        );
      },
    );

    test(
      'a pause that lands mid-fetch leaves the row paused and no file',
      () async {
        final plugins = _GatedPlugins();
        final (:db, :svc, :tmp) = _make(plugins: plugins);
        final seeded = await _seed(db, chapterCount: 1);
        final target = seeded.chapterIds.first;
        plugins.gate('https://example.test/ch0');

        await svc.enqueue(target);
        await _until(() => plugins.calls.length == 1);
        await svc.pause(target);
        plugins.release('https://example.test/ch0');
        await _until(() => plugins.finished == 1);
        await Future<void>.delayed(const Duration(milliseconds: 100));

        expect(await _status(db, target), 'paused');
        final files = tmp
            .listSync(recursive: true)
            .whereType<File>()
            .where((f) => !p.basename(f.path).endsWith('.json'));
        expect(files, isEmpty, reason: 'a paused chapter was written anyway');
      },
    );

    test(
      'a second service on the same database cannot delete the file',
      () async {
        // The same race across two service instances (a provider rebuild
        // while a drain is running): the in-memory rule cannot see the
        // other instance, so the database state has to stop it.
        final plugins = _GatedPlugins();
        final (:db, :svc, :tmp) = _make(plugins: plugins);
        final second = DownloadService(
          db: db,
          plugins: () async => plugins,
          storeProvider: () async => LocalChapterStore(tmp),
          retryBackoff: (_) => Duration.zero,
        );
        final seeded = await _seed(db, chapterCount: 1);
        final target = seeded.chapterIds.first;
        plugins.gate('https://example.test/ch0');

        await svc.enqueue(target);
        await _until(() => plugins.calls.length == 1);
        await svc.pause(target);
        // The second instance resumes it and downloads it in full.
        await second.resume(target);
        await _until(() async => (await _status(db, target)) == 'done');

        plugins.release('https://example.test/ch0');
        await _until(() => plugins.finished == 2);
        await Future<void>.delayed(const Duration(milliseconds: 100));

        final row = await (db.select(
          db.downloads,
        )..where((t) => t.chapterId.equals(target))).getSingle();
        expect(row.status, 'done');
        expect(File(row.localPath!).existsSync(), isTrue);
      },
    );

    test('resume ignores a row that is not paused', () async {
      final (:db, :svc, tmp: _) = _make();
      final seeded = await _seed(db);
      final target = seeded.chapterIds.first;
      await svc.enqueue(target);
      await _waitForWorkerIdle(db);

      await svc.resume(target);

      final row = await (db.select(
        db.downloads,
      )..where((t) => t.chapterId.equals(target))).getSingle();
      expect(row.status, 'done');
    });
  });

  group('DownloadService.watchStatuses', () {
    test('emits empty map initially, then updates as rows land', () async {
      final (:db, :svc, tmp: _) = _make();
      final seeded = await _seed(db);
      final iter = StreamIterator(svc.watchStatuses());
      try {
        expect(await iter.moveNext(), isTrue);
        expect(iter.current, isEmpty);

        await svc.enqueue(seeded.chapterIds.first);
        // Worker runs immediately — we may see queued AND/OR done emissions.
        // Walk forward until we see a `done` for our chapter id.
        var saw = DownloadStatus.queued;
        while (saw != DownloadStatus.done) {
          expect(await iter.moveNext(), isTrue);
          final cur = iter.current[seeded.chapterIds.first];
          if (cur != null) saw = cur;
        }
      } finally {
        await iter.cancel();
      }
    });
  });

  group('DownloadService.rescanStorage', () {
    // The scenario this exists for: the user reinstalls (or restores a
    // backup), so every autoincrement id is different, but the chapter
    // files are still sitting in the folder they chose. Detection has to
    // work off the paths alone.
    test('re-attaches downloads to a database with all-new ids', () async {
      final first = _make();
      final seededA = await _seed(first.db, chapterCount: 2);
      for (final id in seededA.chapterIds) {
        await first.svc.enqueue(id);
      }
      await _waitForWorkerIdle(first.db);
      expect(await first.db.select(first.db.downloads).get(), hasLength(2));

      // A fresh database over the SAME folder. Burn some ids first so the
      // new rows cannot coincidentally match the old ones — that is what
      // made the previous `<chapterId>.txt` layout undetectable.
      final db2 = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db2.close);
      for (var i = 0; i < 5; i++) {
        await db2
            .into(db2.novels)
            .insert(
              NovelsCompanion.insert(
                sourceId: 'filler',
                url: '/filler/$i',
                title: 'Filler',
              ),
            );
      }
      final seededB = await _seed(db2, chapterCount: 2);
      expect(seededB.novelId, isNot(seededA.novelId));

      final svc2 = DownloadService(
        db: db2,
        plugins: () async => _FakePlugins(),
        storeProvider: () async => LocalChapterStore(first.tmp),
      );
      expect(await svc2.rescanStorage(), 2);

      final rows = await db2.select(db2.downloads).get();
      expect(rows, hasLength(2));
      expect(rows.map((r) => r.chapterId).toSet(), seededB.chapterIds.toSet());
      for (final r in rows) {
        expect(DownloadStatus.fromKey(r.status), DownloadStatus.done);
        expect(File(r.localPath!).existsSync(), isTrue);
      }
    });

    test('is idempotent and leaves existing rows alone', () async {
      final (:db, :svc, tmp: _) = _make();
      final seeded = await _seed(db, chapterCount: 2);
      await svc.enqueue(seeded.chapterIds.first);
      await _waitForWorkerIdle(db);

      // Everything already downloaded is already tracked, so a rescan
      // must attach nothing rather than duplicating the row.
      expect(await svc.rescanStorage(), 0);
      expect(await db.select(db.downloads).get(), hasLength(1));
    });

    test('ignores files that belong to no known chapter', () async {
      final (:db, :svc, :tmp) = _make();
      final seeded = await _seed(db);
      await svc.enqueue(seeded.chapterIds.first);
      await _waitForWorkerIdle(db);

      // A folder left behind by a novel the user removed from their
      // library — well-formed names, but nothing in the DB matches.
      final orphan = Directory(
        p.join(tmp.path, kChaptersDirName, 'ghost_source', 'Ghost [deadbeef]'),
      );
      await orphan.create(recursive: true);
      await File(
        p.join(orphan.path, '0001 - Ghost [12345678].txt'),
      ).writeAsString('body');

      expect(await svc.rescanStorage(), 0);
      expect(await db.select(db.downloads).get(), hasLength(1));
    });
  });

  group('DownloadService retry with backoff', () {
    test('a transient failure is retried and then succeeds', () async {
      final plugins = _FailNTimesPlugins(failuresBeforeSuccess: 2);
      final (:db, :svc, tmp: _) = _make(plugins: plugins);
      final seeded = await _seed(db, chapterCount: 1);

      await svc.enqueue(seeded.chapterIds.first);
      await _waitForWorkerIdle(db);

      // Three calls total: two failures then the success. Before the
      // retry existed, the first blip marked the row failed and the
      // user had to notice and tap Retry.
      expect(plugins.calls, 3);
      final row = await (db.select(
        db.downloads,
      )..where((t) => t.chapterId.equals(seeded.chapterIds.first))).getSingle();
      expect(DownloadStatus.fromKey(row.status), DownloadStatus.done);
    });

    test('gives up after three attempts rather than looping', () async {
      final plugins = _FailNTimesPlugins(failuresBeforeSuccess: 99);
      final (:db, :svc, tmp: _) = _make(plugins: plugins);
      final seeded = await _seed(db, chapterCount: 1);

      await svc.enqueue(seeded.chapterIds.first);
      await _waitForWorkerIdle(db);

      expect(plugins.calls, 3);
      final row = await (db.select(
        db.downloads,
      )..where((t) => t.chapterId.equals(seeded.chapterIds.first))).getSingle();
      expect(DownloadStatus.fromKey(row.status), DownloadStatus.failed);
      expect(row.error, contains('always down'));
    });

    test('the default schedule is 2s then 4s', () {
      expect(defaultRetryBackoff(0), const Duration(seconds: 2));
      expect(defaultRetryBackoff(1), const Duration(seconds: 4));
      expect(defaultRetryBackoff(2), const Duration(seconds: 8));
    });
  });

  group('DownloadService per-source concurrency', () {
    test('different sources download at the same time', () async {
      final plugins = _ConcurrencyProbe();
      final (:db, :svc, tmp: _) = _make(plugins: plugins);
      await _seedSource(db, 'alpha');
      await _seedSource(db, 'beta');
      await _seedSource(db, 'gamma');

      final all = await db.select(db.chapters).get();
      await svc.enqueueMany(all.map((c) => c.id));
      await _waitForWorkerIdle(db, timeout: const Duration(seconds: 20));

      expect(await db.select(db.downloads).get(), hasLength(6));
      // The point of the change: more than one source in flight at once.
      expect(plugins.maxConcurrent, greaterThan(1));
    });

    test('one source never exceeds the per-source limit', () async {
      // This used to assert exactly 1, which was the deliberate design:
      // never hit one site with more than one request. It cost the user
      // the thing they actually noticed — a chapter is network-bound, so
      // "one at a time" meant a 200-chapter novel took 200 round-trips
      // end to end.
      //
      // The invariant that replaced it is the one worth keeping: however
      // deep the queue, a source is never hit harder than the setting
      // allows, and that ceiling is enforced by the SCHEDULER rather
      // than by whatever the queue happens to contain. `parallel_chapters
      // _test.dart` covers the other half — that it really does overlap.
      final plugins = _ConcurrencyProbe();
      final (:db, :svc, tmp: _) = _make(plugins: plugins);
      await AppSettingsService(db).setParallelChapterLimit(2);
      await _seedSource(db, 'alpha', chapterCount: 6);

      final all = await db.select(db.chapters).get();
      await svc.enqueueMany(all.map((c) => c.id));
      await _waitForWorkerIdle(db, timeout: const Duration(seconds: 20));

      expect(
        plugins.maxConcurrentPerSource['alpha'],
        lessThanOrEqualTo(2),
        reason: 'the scheduler hit one site harder than the user allowed',
      );
    });
  });

  group('DownloadService.pruneReadDownloads', () {
    /// Downloads every chapter, then marks [readCount] of them read.
    Future<void> downloadAndRead(
      AppDatabase db,
      DownloadService svc,
      List<int> chapterIds, {
      required int readCount,
    }) async {
      await svc.enqueueMany(chapterIds);
      await _waitForWorkerIdle(db);
      for (final id in chapterIds.take(readCount)) {
        await (db.update(db.chapters)..where((t) => t.id.equals(id))).write(
          const ChaptersCompanion(isRead: Value(true)),
        );
      }
    }

    test('does nothing while the setting is off (the default)', () async {
      // Off by default matters more here than anywhere else in the app:
      // the alternative is silently deleting files the user chose to
      // download.
      final (:db, :svc, tmp: _) = _make();
      final seeded = await _seed(db, chapterCount: 4);
      await downloadAndRead(db, svc, seeded.chapterIds, readCount: 4);

      final removed = await svc.pruneReadDownloads(
        novelId: seeded.novelId,
        currentChapterId: seeded.chapterIds.last,
      );
      expect(removed, 0);
      expect(await db.select(db.downloads).get(), hasLength(4));
    });

    test('keeps a sliding window of the most recent read chapters', () async {
      final (:db, :svc, tmp: _) = _make();
      final seeded = await _seed(db, chapterCount: 5);
      await AppSettingsService(db).setKeepReadChapters(2);
      await downloadAndRead(db, svc, seeded.chapterIds, readCount: 5);

      final removed = await svc.pruneReadDownloads(
        novelId: seeded.novelId,
        currentChapterId: seeded.chapterIds[4],
      );

      // Reading chapter 5 with a window of 2 keeps 4 and 5, drops 1-3.
      expect(removed, 3);
      final left = await db.select(db.downloads).get();
      expect(left.map((r) => r.chapterId).toSet(), {
        seeded.chapterIds[3],
        seeded.chapterIds[4],
      });
    });

    test('zero deletes a chapter as soon as it is read', () async {
      final (:db, :svc, tmp: _) = _make();
      final seeded = await _seed(db, chapterCount: 3);
      await AppSettingsService(db).setKeepReadChapters(0);
      await downloadAndRead(db, svc, seeded.chapterIds, readCount: 1);

      final removed = await svc.pruneReadDownloads(
        novelId: seeded.novelId,
        currentChapterId: seeded.chapterIds.first,
      );
      expect(removed, 1);
      expect(await db.select(db.downloads).get(), hasLength(2));
    });

    test('NEVER deletes a bookmarked chapter', () async {
      // A bookmark is the user explicitly saying "keep this". No window
      // setting may override that.
      final (:db, :svc, tmp: _) = _make();
      final seeded = await _seed(db, chapterCount: 3);
      await AppSettingsService(db).setKeepReadChapters(0);
      await downloadAndRead(db, svc, seeded.chapterIds, readCount: 3);
      await (db.update(db.chapters)
            ..where((t) => t.id.equals(seeded.chapterIds.first)))
          .write(const ChaptersCompanion(isBookmarked: Value(true)));

      await svc.pruneReadDownloads(
        novelId: seeded.novelId,
        currentChapterId: seeded.chapterIds.last,
      );

      final left = await db.select(db.downloads).get();
      expect(left.map((r) => r.chapterId), contains(seeded.chapterIds.first));
    });

    test('never touches unread chapters or ones ahead of you', () async {
      // Going back a chapter must not delete what you are about to
      // re-read, and nothing unread is ever a candidate.
      final (:db, :svc, tmp: _) = _make();
      final seeded = await _seed(db, chapterCount: 5);
      await AppSettingsService(db).setKeepReadChapters(0);
      await downloadAndRead(db, svc, seeded.chapterIds, readCount: 2);

      await svc.pruneReadDownloads(
        novelId: seeded.novelId,
        currentChapterId: seeded.chapterIds[1],
      );

      final left = (await db.select(db.downloads).get())
          .map((r) => r.chapterId)
          .toSet();
      // 3, 4, 5 are unread and untouched.
      expect(left, containsAll(seeded.chapterIds.sublist(2)));
    });

    test('the on-disk file goes with the row', () async {
      final (:db, :svc, tmp: _) = _make();
      final seeded = await _seed(db, chapterCount: 2);
      await AppSettingsService(db).setKeepReadChapters(0);
      await downloadAndRead(db, svc, seeded.chapterIds, readCount: 2);
      final row = await (db.select(
        db.downloads,
      )..where((t) => t.chapterId.equals(seeded.chapterIds.first))).getSingle();
      final path = row.localPath!;
      expect(File(path).existsSync(), isTrue);

      await svc.pruneReadDownloads(
        novelId: seeded.novelId,
        currentChapterId: seeded.chapterIds.last,
      );
      // Reclaiming space is the entire point — an orphaned file would
      // make the feature a no-op that also loses the user's index.
      expect(File(path).existsSync(), isFalse);
    });
  });

  group('DownloadService.reindexStorage — files deleted outside the app', () {
    test(
      'a chapter deleted from a file manager stops being downloaded',
      () async {
        // THE REPORTED BUG: chapters live in a folder the user owns, they
        // deleted one, and the app kept showing it as downloaded — so it
        // would not re-download (the queue skips `done`) and failed to
        // open offline.
        final (:db, :svc, tmp: _) = _make();
        final seeded = await _seed(db, chapterCount: 3);
        await svc.enqueueMany(seeded.chapterIds);
        await _waitForWorkerIdle(db);
        expect(await db.select(db.downloads).get(), hasLength(3));

        final victim = await (db.select(
          db.downloads,
        )..where((t) => t.chapterId.equals(seeded.chapterIds[1]))).getSingle();
        File(victim.localPath!).deleteSync();

        final result = await svc.reindexStorage();
        expect(result, isNotNull);
        expect(result!.removed, 1);
        expect(result.attached, 0);

        final left = await db.select(db.downloads).get();
        expect(
          left.map((r) => r.chapterId),
          isNot(contains(seeded.chapterIds[1])),
        );
        expect(left, hasLength(2));
      },
    );

    test('a re-download is possible after the row is dropped', () async {
      // The consequence that made the bug user-visible: `enqueue` skips
      // rows that are already `done`, so a stale row made the chapter
      // permanently un-redownloadable.
      final (:db, :svc, tmp: _) = _make();
      final seeded = await _seed(db, chapterCount: 1);
      await svc.enqueue(seeded.chapterIds.first);
      await _waitForWorkerIdle(db);

      final row = await (db.select(db.downloads)).getSingle();
      File(row.localPath!).deleteSync();
      await svc.reindexStorage();

      await svc.enqueue(seeded.chapterIds.first);
      await _waitForWorkerIdle(db);
      final again = await (db.select(db.downloads)).getSingle();
      expect(DownloadStatus.fromKey(again.status), DownloadStatus.done);
      expect(File(again.localPath!).existsSync(), isTrue);
    });

    test('deleting EVERYTHING drops every row', () async {
      // The old code returned early on an empty scan, so wiping the
      // folder pruned nothing at all.
      final (:db, :svc, :tmp) = _make();
      final seeded = await _seed(db, chapterCount: 3);
      await svc.enqueueMany(seeded.chapterIds);
      await _waitForWorkerIdle(db);

      Directory(p.join(tmp.path, kChaptersDirName)).deleteSync(recursive: true);

      final result = await svc.reindexStorage();
      expect(result!.removed, 3);
      expect(await db.select(db.downloads).get(), isEmpty);
    });

    test('queued and failed rows are never pruned', () async {
      // They have no file BY DEFINITION, so "the file is missing" is not
      // evidence of anything — dropping them would cancel work the user
      // asked for.
      final (:db, :svc, tmp: _) = _make();
      final seeded = await _seed(db, chapterCount: 2);
      await db
          .into(db.downloads)
          .insert(
            DownloadsCompanion.insert(
              chapterId: seeded.chapterIds[0],
              status: DownloadStatus.queued.key,
            ),
          );
      await db
          .into(db.downloads)
          .insert(
            DownloadsCompanion.insert(
              chapterId: seeded.chapterIds[1],
              status: DownloadStatus.failed.key,
            ),
          );

      final result = await svc.reindexStorage();
      expect(result!.removed, 0);
      expect(await db.select(db.downloads).get(), hasLength(2));
    });

    test('an UNREADABLE folder prunes nothing and reports failure', () async {
      // The dangerous case. A revoked SAF grant makes the walk throw; if
      // that were reported as "the folder is empty", every download row
      // would be deleted over a transient permission error.
      final (:db, :svc, tmp: _) = _make();
      final seeded = await _seed(db, chapterCount: 2);
      await svc.enqueueMany(seeded.chapterIds);
      await _waitForWorkerIdle(db);

      final broken = DownloadService(
        db: db,
        plugins: () async => _FakePlugins(),
        storeProvider: () async => _UnreadableStore(),
        retryBackoff: (_) => Duration.zero,
      );
      expect(await broken.reindexStorage(), isNull);
      expect(await db.select(db.downloads).get(), hasLength(2));
    });
  });

  group('importing a chapters folder from another device', () {
    /// Writes a novel folder (chapters + index.json) with no matching
    /// rows in [db] — a folder copied over from another phone.
    Future<void> writeOrphanFolder(
      Directory tmp, {
      String sourceId = 'src',
      String novelUrl = '/novel/copied',
      String title = 'Copied Novel',
      int chapters = 3,
    }) async {
      final store = LocalChapterStore(tmp);
      for (var i = 1; i <= chapters; i++) {
        await store.writeChapter(
          ChapterRef(
            sourceId: sourceId,
            novelUrl: novelUrl,
            novelTitle: title,
            chapterUrl: '/c$i',
            chapterName: 'Chapter $i',
            order: i,
          ),
          'Body of chapter $i',
        );
      }
    }

    test('rebuilds the novel, its chapters, and the downloads', () async {
      // Before this, the scan found every file and dropped it — there
      // was nothing to attach to, so a copied folder was invisible.
      final (:db, :svc, :tmp) = _make();
      await writeOrphanFolder(tmp);
      expect(await db.select(db.novels).get(), isEmpty);

      final result = await svc.reindexStorage();

      expect(result!.novelsImported, 1);
      final novels = await db.select(db.novels).get();
      expect(novels, hasLength(1));
      expect(novels.single.title, 'Copied Novel');
      expect(novels.single.url, '/novel/copied');
      // In the library — someone who downloaded it plainly had it there,
      // and leaving it out would hide the chapters this recovers.
      expect(novels.single.inLibrary, isTrue);

      expect(await db.select(db.chapters).get(), hasLength(3));
      // And the files are adopted in the SAME sweep, not the next one.
      expect(result.attached, 3);
      expect(await db.select(db.downloads).get(), hasLength(3));
    });

    test('chapter names are recovered from the file names', () async {
      final (:db, :svc, :tmp) = _make();
      await writeOrphanFolder(tmp, chapters: 2);

      await svc.reindexStorage();

      final chapters = await (db.select(
        db.chapters,
      )..orderBy([(t) => OrderingTerm.asc(t.sourceOrder)])).get();
      // Numeric prefix and identity key stripped back off.
      expect(chapters.map((c) => c.name), ['Chapter 1', 'Chapter 2']);
      // Reading order preserved without needing the source.
      expect(chapters.map((c) => c.url), ['/c1', '/c2']);
    });

    test('a second sweep imports nothing more', () async {
      // Idempotence matters: this runs automatically, so a bug here
      // would duplicate the user's library a little more every hour.
      final (:db, :svc, :tmp) = _make();
      await writeOrphanFolder(tmp);

      expect((await svc.reindexStorage())!.novelsImported, 1);
      final second = await svc.reindexStorage();
      expect(second!.novelsImported, 0);
      expect(await db.select(db.novels).get(), hasLength(1));
      expect(await db.select(db.chapters).get(), hasLength(3));
    });

    test('a folder with no index.json is left alone', () async {
      // The manifest is what proves the folder is ours. Without it there
      // is no URL information, and guessing would fabricate a library.
      final (:db, :svc, :tmp) = _make();
      await writeOrphanFolder(tmp);
      final novelDir = Directory(
        p.join(tmp.path, kChaptersDirName, 'src'),
      ).listSync().whereType<Directory>().single;
      File(p.join(novelDir.path, kChapterIndexFile)).deleteSync();

      final result = await svc.reindexStorage();

      expect(result!.novelsImported, 0);
      expect(await db.select(db.novels).get(), isEmpty);
    });

    test('an existing novel is never duplicated by an import', () async {
      // The folder matches a novel already in the DB, so the import
      // pass must skip it entirely and let the normal attach happen.
      final (:db, :svc, :tmp) = _make();
      final seeded = await _seed(db, chapterCount: 1);
      await svc.enqueue(seeded.chapterIds.first);
      await _waitForWorkerIdle(db);

      final result = await svc.reindexStorage();

      expect(result!.novelsImported, 0);
      expect(await db.select(db.novels).get(), hasLength(1));
    });
  });

  group('chapters copied from another phone for a novel you ALREADY have', () {
    test(
      'files are adopted when the novel and chapters already exist',
      () async {
        // The common case: same extension, same novel, and you copy the
        // chapter files across. Matching is on DERIVED KEYS (sourceId +
        // hash of the novel URL + hash of the chapter URL), so the two
        // devices agree without sharing any database ids.
        final (:db, :svc, :tmp) = _make();
        final seeded = await _seed(db, chapterCount: 3);

        // Write the files as the OTHER phone would have — same source and
        // URLs, but a different local title, and no download rows here.
        final novel = await (db.select(db.novels)).getSingle();
        final chapters = await (db.select(db.chapters)).get();
        final store = LocalChapterStore(tmp);
        for (var i = 0; i < chapters.length; i++) {
          await store.writeChapter(
            ChapterRef(
              sourceId: novel.sourceId,
              novelUrl: novel.url,
              // Deliberately DIFFERENT from the local title: the folder
              // name is half readable text, half key, and only the key
              // is load-bearing.
              novelTitle: 'A Title From The Other Phone',
              chapterUrl: chapters[i].url,
              chapterName: chapters[i].name,
              order: i,
            ),
            'Copied body ${i + 1}',
          );
        }
        expect(await db.select(db.downloads).get(), isEmpty);

        final result = await svc.reindexStorage();

        // Adopted, not imported — the novel was already here.
        expect(result!.attached, 3);
        expect(result.novelsImported, 0);
        expect(await db.select(db.novels).get(), hasLength(1));
        expect(await db.select(db.downloads).get(), hasLength(3));
      },
    );

    test('a novel in the library with NO chapter rows cannot attach', () async {
      // Honest limitation worth pinning: the attach step needs a chapter
      // row to attach TO. Open the novel once (which fetches its chapter
      // list) and the next sweep picks the files up.
      final (:db, :svc, :tmp) = _make();
      await db
          .into(db.novels)
          .insert(
            NovelsCompanion.insert(
              sourceId: 'fake_plugin',
              url: 'https://example.test/novel/abc',
              title: 'In Library, Never Opened',
              inLibrary: const Value(true),
            ),
          );
      final store = LocalChapterStore(tmp);
      await store.writeChapter(
        const ChapterRef(
          sourceId: 'fake_plugin',
          novelUrl: 'https://example.test/novel/abc',
          novelTitle: 'In Library, Never Opened',
          chapterUrl: 'https://example.test/ch0',
          chapterName: 'Chapter 1',
          order: 0,
        ),
        'body',
      );

      final result = await svc.reindexStorage();

      expect(result!.attached, 0);
      // NOT imported either — the novel exists, so the import pass
      // correctly leaves it alone rather than creating a duplicate.
      expect(result.novelsImported, 0);
      expect(await db.select(db.novels).get(), hasLength(1));
    });
  });

  group('SAF duplicate cleanup', () {
    test('a "(1)" copy is deleted and the real file kept', () async {
      // Android's SAF answers "create X.txt" when X.txt exists by making
      // `X (1).txt` and leaving the original — so before `overwrite:
      // true`, every re-download left a copy behind. Those extras were
      // invisible to `scan()` (the generated suffix fell outside the
      // `[key]` naming) and therefore unreachable and undeletable.
      final (:db, :svc, :tmp) = _make();
      final seeded = await _seed(db, chapterCount: 1);
      await svc.enqueue(seeded.chapterIds.first);
      await _waitForWorkerIdle(db);

      final row = await (db.select(db.downloads)).getSingle();
      final real = File(row.localPath!);
      // Reproduce what SAF produced: same name plus " (1)".
      final dupe = File(
        p.join(
          real.parent.path,
          '${p.basenameWithoutExtension(real.path)} (1).txt',
        ),
      )..writeAsStringSync('stale copy');
      expect(dupe.existsSync(), isTrue);

      final result = await svc.reindexStorage();

      expect(result!.duplicatesDeleted, 1);
      expect(dupe.existsSync(), isFalse, reason: 'duplicate not cleaned up');
      // The one that matters must survive — and stay tracked.
      expect(real.existsSync(), isTrue, reason: 'deleted the REAL file');
      expect(result.removed, 0);
      expect(await db.select(db.downloads).get(), hasLength(1));
    });

    test('a lone duplicate is kept — never delete the only copy', () async {
      // If the original was already removed, the "(1)" file IS the
      // chapter. Deleting it because of its name would lose data.
      final (:db, :svc, :tmp) = _make();
      final seeded = await _seed(db, chapterCount: 1);
      await svc.enqueue(seeded.chapterIds.first);
      await _waitForWorkerIdle(db);

      final row = await (db.select(db.downloads)).getSingle();
      final real = File(row.localPath!);
      final onlyCopy = File(
        p.join(
          real.parent.path,
          '${p.basenameWithoutExtension(real.path)} (1).txt',
        ),
      )..writeAsStringSync('the only copy');
      real.deleteSync();

      final result = await svc.reindexStorage();

      expect(result!.duplicatesDeleted, 0);
      expect(onlyCopy.existsSync(), isTrue);
    });
  });

  group('DownloadService.reindexIfStale — the automatic sweep', () {
    test('runs on a fresh install, then not again within the hour', () async {
      final (:db, :svc, tmp: _) = _make();
      final seeded = await _seed(db, chapterCount: 1);
      await svc.enqueue(seeded.chapterIds.first);
      await _waitForWorkerIdle(db);

      final t0 = DateTime(2026, 5, 1, 12);
      expect(await svc.reindexIfStale(now: t0), isNotNull);

      // Launching the app again minutes later must not re-walk the tree
      // — on SAF that is a binder round-trip per novel folder.
      expect(
        await svc.reindexIfStale(now: t0.add(const Duration(minutes: 30))),
        isNull,
      );
      expect(
        await svc.reindexIfStale(now: t0.add(const Duration(hours: 1))),
        isNotNull,
      );
    });

    test('the sweep drops a chapter deleted outside the app', () async {
      // End to end: this is what makes the fix AUTOMATIC rather than
      // something the user has to know to go and tap.
      final (:db, :svc, tmp: _) = _make();
      final seeded = await _seed(db, chapterCount: 2);
      await svc.enqueueMany(seeded.chapterIds);
      await _waitForWorkerIdle(db);

      final row = await (db.select(
        db.downloads,
      )..where((t) => t.chapterId.equals(seeded.chapterIds.first))).getSingle();
      File(row.localPath!).deleteSync();

      final result = await svc.reindexIfStale(now: DateTime(2026, 5, 1, 12));
      expect(result!.removed, 1);
      expect(await db.select(db.downloads).get(), hasLength(1));
    });

    test('an unreadable folder does NOT consume the throttle', () async {
      // Otherwise one transient permission failure would suppress the
      // sweep for a full hour.
      final (:db, tmp: _, svc: _) = _make();
      final broken = DownloadService(
        db: db,
        plugins: () async => _FakePlugins(),
        storeProvider: () async => _UnreadableStore(),
        retryBackoff: (_) => Duration.zero,
      );
      final t0 = DateTime(2026, 5, 1, 12);
      expect(await broken.reindexIfStale(now: t0), isNull);
      expect(await AppSettingsService(db).getLastReindexAt(), isNull);
    });
  });

  group('DownloadStatus.fromKey', () {
    test('round-trips known values', () {
      for (final s in DownloadStatus.values) {
        expect(DownloadStatus.fromKey(s.key), s);
      }
    });

    test('unknown / null defaults to queued', () {
      expect(DownloadStatus.fromKey(null), DownloadStatus.queued);
      expect(DownloadStatus.fromKey('garbage'), DownloadStatus.queued);
    });
  });
}

/// Plugin whose getChapter throws OR succeeds based on a callback —
/// lets the retry test flip behaviour between calls.
class _FlakyPlugins implements PluginService {
  _FlakyPlugins(this.shouldThrow);

  final bool Function() shouldThrow;

  @override
  Future<Map<String, dynamic>> getChapter(
    String pluginId,
    String chapterUrl,
  ) async {
    if (shouldThrow()) throw Exception('flaky');
    return const {
      'paragraphs': <String>['ok'],
    };
  }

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

/// Holds a chapter's FIRST fetch until the test releases it — the plugin
/// call that Pause and Cancel cannot abort. Later fetches of the same
/// chapter answer at once.
class _GatedPlugins extends _FakePlugins {
  final List<String> calls = [];
  int finished = 0;
  final Map<String, Completer<void>> _gates = {};

  void gate(String url) => _gates[url] = Completer<void>();
  void release(String url) => _gates[url]!.complete();

  @override
  Future<Map<String, dynamic>> getChapter(String pluginId, String url) async {
    final firstCall = !calls.contains(url);
    calls.add(url);
    if (firstCall) await _gates[url]?.future;
    finished++;
    return const {
      'paragraphs': <String>['body'],
    };
  }
}

/// Fails the first [failuresBeforeSuccess] calls, then succeeds.
/// (Distinct from `_FlakyPlugins`, which is driven by a callback.)
class _FailNTimesPlugins extends _FakePlugins {
  _FailNTimesPlugins({required this.failuresBeforeSuccess});

  final int failuresBeforeSuccess;
  int calls = 0;

  @override
  Future<Map<String, dynamic>> getChapter(String pluginId, String url) async {
    calls++;
    if (calls <= failuresBeforeSuccess) {
      throw Exception('always down');
    }
    return const {
      'paragraphs': <String>['recovered'],
    };
  }
}

/// Records how many fetches overlap, overall and within one source, so
/// the scheduler's "parallel across sources, serial within one" shape
/// can be asserted rather than assumed.
class _ConcurrencyProbe extends _FakePlugins {
  int _inFlight = 0;
  int maxConcurrent = 0;
  final Map<String, int> _inFlightPerSource = {};
  final Map<String, int> maxConcurrentPerSource = {};

  @override
  Future<Map<String, dynamic>> getChapter(String pluginId, String url) async {
    _inFlight++;
    _inFlightPerSource[pluginId] = (_inFlightPerSource[pluginId] ?? 0) + 1;
    maxConcurrent = maxConcurrent > _inFlight ? maxConcurrent : _inFlight;
    final perSource = _inFlightPerSource[pluginId]!;
    final seenForSource = maxConcurrentPerSource[pluginId] ?? 0;
    maxConcurrentPerSource[pluginId] = seenForSource > perSource
        ? seenForSource
        : perSource;
    try {
      // Long enough that a serial scheduler could not overlap two.
      await Future<void>.delayed(const Duration(milliseconds: 60));
      return const {
        'paragraphs': <String>['body'],
      };
    } finally {
      _inFlight--;
      _inFlightPerSource[pluginId] = _inFlightPerSource[pluginId]! - 1;
    }
  }
}

/// A store whose scan throws — models a revoked SAF grant, and proves a
/// failed walk never prunes. Everything else is inherited.
class _UnreadableStore extends FakeChapterStore {
  @override
  Future<List<DetectedChapter>> scan() async =>
      throw const FileSystemException('permission denied');
}
