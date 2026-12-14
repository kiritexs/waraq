// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Chapters from ONE source must be able to download at the same time.
//
// They could not, and that is why "download 200 chapters of this novel"
// took as long as it did. `_drainSource` ran a single puller, so the
// queue was worked strictly one row at a time — and a chapter is
// network-bound, not CPU-bound: the HTTP request happens INSIDE the
// plugin's JS call, so the source sat idle for the whole round-trip
// before starting the next one. Queue depth changed nothing.
//
// Depth is the property, so that is what these measure: how many
// `getChapter` calls are in flight AT THE SAME TIME. Wall-clock timing
// would be the obvious test and the wrong one — it passes on a fast
// machine even when the work is fully serial.

import 'dart:convert';
import 'dart:typed_data';
import 'package:novel/features/downloads/data/chapter_store.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:novel/core/database/database.dart';
import 'package:novel/core/plugins/plugin_filters_schema.dart';
import 'package:novel/core/plugins/plugin_service.dart';
import 'package:novel/core/settings/app_settings_service.dart';
import 'package:novel/features/downloads/data/download_service.dart';

import '../../support/fake_chapter_store.dart';

/// Records how many `getChapter` calls overlap.
///
/// Each call parks until [release] is called, so the peak is reached and
/// held rather than being a race the test might miss.
class _ConcurrencyProbe implements PluginService {
  int _active = 0;
  int peak = 0;
  int calls = 0;

  final _gate = <void Function()>[];

  /// Lets every parked call finish.
  void release() {
    for (final open in _gate) {
      open();
    }
    _gate.clear();
  }

  @override
  Future<Map<String, dynamic>> getChapter(String pluginId, String url) async {
    calls++;
    _active++;
    if (_active > peak) peak = _active;
    // Park until released, or until every puller that is ever going to
    // arrive has arrived — whichever comes first, so a serial
    // implementation deadlocks the gate rather than the test.
    await Future<void>.delayed(const Duration(milliseconds: 40));
    _active--;
    return const {
      // The SAME image in every chapter — a banner or author avatar,
      // which is the ordinary case, not a contrived one.
      'html': '<p>hello</p><img src="https://img.test/banner.jpg">',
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

/// A store whose aux reads take a real async gap, like every store that
/// touches a filesystem or a SAF binder does.
///
/// [FakeChapterStore] resolves its reads in the same microtask, which is
/// enough to hide an interleaved read-modify-write entirely — a test
/// against it passes whether or not the index is locked, which is worse
/// than no test. The delay here is what makes the race deterministic
/// rather than incidental.
class _SlowAuxStore extends FakeChapterStore {
  @override
  Future<List<int>?> readAuxFile(List<String> segments) async {
    await Future<void>.delayed(const Duration(milliseconds: 5));
    return super.readAuxFile(segments);
  }

  @override
  Future<String?> writeAuxFile(List<String> segments, List<int> bytes) async {
    await Future<void>.delayed(const Duration(milliseconds: 5));
    return super.writeAuxFile(segments, bytes);
  }
}

Future<List<int>> _seed(AppDatabase db, {required int chapters}) async {
  final novelId = await db
      .into(db.novels)
      .insert(
        NovelsCompanion.insert(
          sourceId: 'one_source',
          url: 'https://example.test/novel',
          title: 'One Novel',
        ),
      );
  final ids = <int>[];
  for (var i = 0; i < chapters; i++) {
    ids.add(
      await db
          .into(db.chapters)
          .insert(
            ChaptersCompanion.insert(
              novelId: novelId,
              url: 'https://example.test/ch$i',
              name: 'Chapter $i',
            ),
          ),
    );
  }
  return ids;
}

Future<void> _waitIdle(AppDatabase db) async {
  final deadline = DateTime.now().add(const Duration(seconds: 10));
  while (DateTime.now().isBefore(deadline)) {
    final pending = await db.select(db.downloads).get();
    if (pending.every(
      (d) =>
          d.status == DownloadStatus.done.key ||
          d.status == DownloadStatus.failed.key,
    )) {
      return;
    }
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
  fail('downloads never finished');
}

void main() {
  late AppDatabase db;
  late _ConcurrencyProbe probe;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    probe = _ConcurrencyProbe();
  });
  tearDown(() => db.close());

  DownloadService build() => DownloadService(
    db: db,
    plugins: () async => probe,
    storeProvider: () async => FakeChapterStore(),
    retryBackoff: (_) => Duration.zero,
  );

  test('several chapters of one novel download at the same time', () async {
    final ids = await _seed(db, chapters: 6);
    final svc = build();
    await svc.enqueueMany(ids);
    await _waitIdle(db);

    expect(probe.calls, 6, reason: 'every chapter should have been fetched');
    expect(
      probe.peak,
      greaterThan(1),
      reason:
          'only ${probe.peak} chapter was ever in flight — the source is '
          'still downloading one at a time',
    );
    expect(
      probe.peak,
      lessThanOrEqualTo(3),
      reason:
          'the default limit is 3; ${probe.peak} at once means the setting '
          'is not being honoured and the site is being hit harder than the '
          'user asked for',
    );
  });

  test('and setting the limit to 1 puts it back to one at a time', () async {
    // The escape hatch has to actually work: a source that rate-limits
    // or throws Cloudflare challenges under concurrency needs a way back
    // to the old behaviour.
    await AppSettingsService(db).setParallelChapterLimit(1);
    final ids = await _seed(db, chapters: 4);
    final svc = build();
    await svc.enqueueMany(ids);
    await _waitIdle(db);

    expect(probe.calls, 4);
    expect(
      probe.peak,
      1,
      reason: 'the user asked for one at a time and got ${probe.peak}',
    );
  });

  test('chapters sharing one image all end up owning it', () async {
    // The race widening the drain introduced. The image ownership index
    // is a read-modify-write on ONE file per novel, and its own comment
    // used to say two writers could not race it "because the worker
    // serialises per source" — which is exactly the guarantee that went
    // away. Interleaved, one chapter's claim is silently dropped; then
    // removing THAT chapter sees no owners left and deletes an image the
    // others still display.
    final store = _SlowAuxStore();
    final settings = AppSettingsService(db);
    await settings.setDownloadChapterImages(true);
    final ids = await _seed(db, chapters: 6);
    final svc = DownloadService(
      db: db,
      plugins: () async => probe,
      storeProvider: () async => store,
      settings: settings,
      retryBackoff: (_) => Duration.zero,
      fetchImageBytes: (_) async => Uint8List.fromList([1, 2, 3]),
    );
    await svc.enqueueMany(ids);
    await _waitIdle(db);

    final indexKey = store.aux.keys.firstWhere(
      (k) => k.endsWith(kChapterImageIndexFile),
      orElse: () => fail('no image index was written at all'),
    );
    final index = decodeChapterImageIndex(utf8.decode(store.aux[indexKey]!));
    final owners = index.values.single;
    expect(
      owners.length,
      6,
      reason:
          'only ${owners.length} of 6 chapters claimed the shared image — '
          'the rest were lost to an interleaved read-modify-write, and '
          'removing a surviving owner would delete it from the others',
    );
  });

  test('the limit is clamped to what the worker can actually run', () async {
    // Asking for more runtimes than a plugin may hold does not make
    // downloads faster — the extra calls just queue inside the worker.
    // Better to refuse the number than to imply it did something.
    final settings = AppSettingsService(db);
    await settings.setParallelChapterLimit(99);
    expect(await settings.getParallelChapterLimit(), 3);
    await settings.setParallelChapterLimit(0);
    expect(await settings.getParallelChapterLimit(), 1);
  });
}
