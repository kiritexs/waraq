// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// What a download run tells the user.
//
// This file exists because the first version of the notification work
// shipped a Downloads channel, a Downloads settings switch, and a
// `showDownloadsComplete` method that NOTHING EVER CALLED. Everything
// compiled, the switch flipped, the channel appeared in Android
// settings, and no download ever produced a notification. That is the
// "defined but not wired in" failure this project has hit before, and
// the only thing that catches it is a test that asserts the post
// actually happens.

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

class _FakePlugins implements PluginService {
  final Set<String> failFor = {};

  @override
  Future<Map<String, dynamic>> getChapter(String sourceId, String url) async {
    if (failFor.contains(url)) throw Exception('source down');
    return {
      'paragraphs': ['Body text.'],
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
  late _FakePlugins plugins;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    tmp = Directory.systemTemp.createTempSync('waraq_dl_notif_');
    notifier = FakeNotificationService();
    plugins = _FakePlugins();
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

  Future<List<int>> seed(int count) async {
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
    final ids = <int>[];
    for (var i = 0; i < count; i++) {
      ids.add(
        await db
            .into(db.chapters)
            .insert(
              ChaptersCompanion.insert(
                novelId: novelId,
                url: 'https://x.test/n/$i',
                name: 'Chapter $i',
              ),
            ),
      );
    }
    return ids;
  }

  /// Waits for the worker to drain rather than sleeping a fixed time.
  Future<void> settle() async {
    for (var i = 0; i < 200; i++) {
      final pending = await (db.select(
        db.downloads,
      )..where((t) => t.status.isIn(['queued', 'downloading']))).get();
      if (pending.isEmpty) return;
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    fail('the download queue never drained');
  }

  test('a finished run posts one summary, not one per chapter', () async {
    // Fifty notifications for a fifty-chapter novel is indistinguishable
    // from spam.
    final ids = await seed(4);
    await build().enqueueMany(ids);
    await settle();

    expect(notifier.downloadRuns, hasLength(1));
    expect(notifier.downloadRuns.single, (completed: 4, failed: 0));
  });

  test('failures are counted and named in the same summary', () async {
    final ids = await seed(3);
    plugins.failFor.add('https://x.test/n/1');
    await build().enqueueMany(ids);
    await settle();

    expect(notifier.downloadRuns.single, (completed: 2, failed: 1));
  });

  test('progress is posted while the run works', () async {
    final ids = await seed(3);
    await build().enqueueMany(ids);
    await settle();

    expect(notifier.downloadProgress, isNotEmpty);
    // The total is recomputed each time, so it never reads "3 of 2".
    for (final p in notifier.downloadProgress) {
      expect(p.current, lessThanOrEqualTo(p.total));
    }
  });

  test('the ongoing progress notification is cleared at the end', () async {
    // An ongoing notification that outlives its task sits in the shade
    // until the app is force-stopped.
    final ids = await seed(2);
    await build().enqueueMany(ids);
    await settle();

    expect(notifier.cancelled, contains(-201));
  });

  test('an empty queue announces nothing', () async {
    // The service kicks its worker on construction, on every launch.
    // A "0 downloaded" notification at every cold start would be
    // absurd.
    build();
    await Future<void>.delayed(const Duration(milliseconds: 50));

    expect(notifier.downloadRuns, isEmpty);
    expect(notifier.downloadProgress, isEmpty);
  });

  test('turning the setting off silences the summary', () async {
    await AppSettingsService(db).setNotifyDownloads(false);
    final ids = await seed(2);
    await build().enqueueMany(ids);
    await settle();

    expect(notifier.downloadRuns, isEmpty);
    expect(notifier.downloadProgress, isEmpty);
  });

  test('a cancelled download is neither completed nor failed', () async {
    // Cancelling is the user's decision, not an outcome to report as
    // either success or error.
    final ids = await seed(1);
    final svc = build();
    await svc.enqueueMany(ids);
    await settle();
    notifier.downloadRuns.clear();

    await svc.cancel(ids.first);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(notifier.downloadRuns, isEmpty);
  });
}
