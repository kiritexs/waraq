// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Two races at the download worker's run boundary.
//
// Both live in the window between the drain loop deciding there is
// nothing left and `_workerRunning` being released. Neither is
// reproducible by looking at the code for a moment; both are trivially
// reproducible by enqueuing in that window.

import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:novel/core/database/database.dart';
import 'package:novel/core/plugins/plugin_service.dart';
import 'package:novel/core/settings/app_settings_service.dart';
import 'package:novel/features/downloads/data/download_service.dart';
import 'package:novel/features/downloads/data/local_chapter_store.dart';

import '../../support/fake_notification_service.dart';

class _SlowPlugins implements PluginService {
  /// Lets a test hold a fetch open and enqueue while the worker is
  /// still inside its loop.
  Duration delay = Duration.zero;

  @override
  Future<Map<String, dynamic>> getChapter(String sourceId, String url) async {
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    return {
      'paragraphs': ['Body.'],
    };
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName} not faked');
}

void main() {
  late AppDatabase db;
  late Directory tmp;
  late FakeNotificationService notifier;
  late _SlowPlugins plugins;
  late int novelId;

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    tmp = Directory.systemTemp.createTempSync('waraq_dl_race_');
    notifier = FakeNotificationService();
    plugins = _SlowPlugins();
    novelId = await db
        .into(db.novels)
        .insert(
          NovelsCompanion.insert(
            sourceId: 'src',
            url: 'https://x.test/n',
            title: 'A Novel',
            inLibrary: const Value(true),
          ),
        );
  });

  tearDown(() async {
    await db.close();
    if (tmp.existsSync()) tmp.deleteSync(recursive: true);
  });

  DownloadService build() => DownloadService(
    db: db,
    plugins: () async => plugins,
    storeProvider: () async => LocalChapterStore(tmp),
    retryBackoff: (_) => Duration.zero,
    notifications: notifier,
    settings: AppSettingsService(db),
  );

  Future<int> chapter(String suffix) => db
      .into(db.chapters)
      .insert(
        ChaptersCompanion.insert(
          novelId: novelId,
          url: 'https://x.test/n/$suffix',
          name: 'Chapter $suffix',
        ),
      );

  Future<int> pending() async {
    final rows = await (db.select(
      db.downloads,
    )..where((t) => t.status.isIn(['queued', 'downloading']))).get();
    return rows.length;
  }

  Future<void> settle({int maxTicks = 400}) async {
    for (var i = 0; i < maxTicks; i++) {
      if (await pending() == 0) return;
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    fail('the queue never drained — a row was stranded');
  }

  test('a chapter queued as the worker finishes is not stranded', () async {
    // THE RACE: `enqueue` calls `_kick`, which no-ops while the worker
    // is still marked running. If that lands after the drain loop has
    // already decided there is nothing left, the row sits `queued`
    // forever — no error, no retry, just a download that never happens
    // and a Cancel button that never goes away.
    final svc = build();
    final first = await chapter('a');
    await svc.enqueue(first);

    // Enqueue repeatedly across the whole tail of the run, so at least
    // one lands inside the window rather than relying on one lucky tick.
    final later = <int>[];
    for (var i = 0; i < 12; i++) {
      final id = await chapter('b$i');
      later.add(id);
      await svc.enqueue(id);
      await Future<void>.delayed(const Duration(milliseconds: 1));
    }

    await settle();
    expect(
      await pending(),
      0,
      reason: 'every queued chapter must eventually be processed',
    );
  });

  test(
    'a run that ends while another begins still reports its own count',
    () async {
      // THE OTHER RACE: the run tally is reset by the next `_kick`. If the
      // summary is read after the guard is released, a run can report the
      // NEXT run's zeroes — the notification silently disappears.
      final svc = build();
      for (var i = 0; i < 3; i++) {
        await svc.enqueue(await chapter('x$i'));
      }
      await settle();

      final reported = notifier.downloadRuns.fold<int>(
        0,
        (sum, r) => sum + r.completed,
      );
      expect(
        reported,
        3,
        reason: 'every completed download must appear in some run summary',
      );
    },
  );

  test('the schema makes an orphan queued row impossible', () async {
    // Worth pinning because it is what lets the drain loop trust its
    // joined query: if a `downloads` row could outlive its chapter, the
    // loop would see no source for it, decide there is no work, and
    // leave a row queued forever. The FK cascade means the row goes with
    // the chapter instead.
    final svc = build();
    final id = await chapter('gone');
    await svc.enqueue(id);
    await settle();

    // Direct insert against a missing chapter is refused outright.
    await expectLater(
      db
          .into(db.downloads)
          .insert(
            DownloadsCompanion.insert(
              chapterId: 999999,
              status: DownloadStatus.queued.key,
            ),
          ),
      throwsA(anything),
    );

    // And deleting a chapter takes its download row with it.
    await (db.delete(db.chapters)..where((t) => t.id.equals(id))).go();
    final left = await db.select(db.downloads).get();
    expect(left, isEmpty);
  });
}
