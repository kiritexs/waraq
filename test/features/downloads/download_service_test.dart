// Unit tests for DownloadService — covers enqueue, the worker loop,
// cancel, retry, remove, plus the watchStatuses stream.
//
// All Drift work runs against an in-memory NativeDatabase and a fake
// PluginService.getChapter — no real network or path_provider.

import 'dart:async';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:novel/core/database/database.dart';
import 'package:novel/core/plugins/plugin_filters_schema.dart';
import 'package:novel/core/plugins/plugin_service.dart';
import 'package:novel/features/downloads/data/download_service.dart';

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
    plugins: plugins ?? _FakePlugins(),
    directoryProvider: () async => tmp,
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
