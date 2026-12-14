// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// The app-wide library update: start, progress, the notification, the
// refusals, cancel — and the background job's side of the lease.

import 'dart:async';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:novel/core/database/database.dart';
import 'package:novel/core/database/database_provider.dart';
import 'package:novel/core/notifications/notification_service.dart';
import 'package:novel/core/plugins/plugin_service.dart';
import 'package:novel/core/settings/app_settings_service.dart';
import 'package:novel/core/settings/update_preferences.dart';
import 'package:novel/features/updates/data/library_update_controller.dart';
import 'package:novel/features/updates/data/library_update_foreground_service.dart';
import 'package:novel/features/updates/data/library_update_rules.dart';
import 'package:novel/features/updates/data/update_lease.dart';
import 'package:novel/features/updates/data/update_worker.dart';
import 'package:novel/features/updates/data/updates_providers.dart';

import '../../support/fake_notification_service.dart';

/// Holds each call open until [release] — so a test can look at an update
/// while it is running.
class _GatedPlugins implements PluginService {
  final List<String> calls = [];
  Completer<void> gate = Completer<void>();

  void release() {
    if (!gate.isCompleted) gate.complete();
  }

  @override
  Future<Map<String, dynamic>> getNovelDetails(
    String sourceId,
    String url,
  ) async {
    calls.add(url);
    await gate.future;
    return {'title': 'x', 'chapters': const []};
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName} not faked');
}

class _FakeForeground implements LibraryUpdateForegroundService {
  final List<({int done, int total, String title})> shown = [];
  int stops = 0;
  VoidCallback? cancelHandler;

  @override
  Future<void> show({
    required String title,
    required String text,
    required int done,
    required int total,
    required String cancelLabel,
    required String channelName,
  }) async => shown.add((done: done, total: total, title: title));

  @override
  Future<void> stop() async => stops++;

  @override
  void onCancel(VoidCallback? handler) => cancelHandler = handler;
}

void main() {
  late AppDatabase db;
  late _GatedPlugins plugins;
  late _FakeForeground foreground;
  late FakeNotificationService notifications;
  late ProviderContainer container;
  var inForeground = true;

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    plugins = _GatedPlugins();
    foreground = _FakeForeground();
    notifications = FakeNotificationService();
    inForeground = true;
    final settings = AppSettingsService(db);
    // Smart update has its own tests; here every novel is checked.
    await settings.setSmartUpdateRules(const {});
    container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        notificationServiceProvider.overrideWithValue(notifications),
        libraryUpdateForegroundServiceProvider.overrideWithValue(foreground),
        appInForegroundProvider.overrideWithValue(() => inForeground),
        libraryRefreshServiceProvider.overrideWith(
          (ref) async => LibraryRefreshService(
            db: db,
            service: plugins,
            settings: settings,
            notifications: notifications,
          ),
        ),
      ],
    );
    for (final name in ['a', 'b']) {
      await db
          .into(db.novels)
          .insert(
            NovelsCompanion.insert(
              sourceId: 'src',
              url: 'https://x.test/$name',
              title: name,
              inLibrary: const Value(true),
            ),
          );
    }
  });

  tearDown(() async {
    plugins.release();
    container.dispose();
    await db.close();
  });

  LibraryUpdateController controller() =>
      container.read(libraryUpdateControllerProvider.notifier);
  LibraryUpdateState state() => container.read(libraryUpdateControllerProvider);

  /// Lets everything that is not waiting on the gate run.
  Future<void> settle() => pumpEventQueue(times: 50);

  test('starts, shows progress and a notification, ends idle', () async {
    final start = await controller().start(
      const LibraryUpdateRequest.library(),
    );
    expect(start, LibraryUpdateStart.started);
    await settle();
    expect(state().isRunning, isTrue);
    expect(state().progress!.total, 2);
    expect(foreground.shown, isNotEmpty);

    plugins.release();
    await settle();
    expect(state().isRunning, isFalse);
    expect(foreground.stops, 1);
    expect(plugins.calls, hasLength(2));
  });

  test('a second start while one runs is refused', () async {
    await controller().start(const LibraryUpdateRequest.library());
    expect(
      await controller().start(const LibraryUpdateRequest.library()),
      LibraryUpdateStart.alreadyRunning,
    );
  });

  test("the background job's lease refuses a manual start", () async {
    final other = UpdateLease(db);
    expect(await other.acquire(), isTrue);
    expect(
      await controller().start(const LibraryUpdateRequest.library()),
      LibraryUpdateStart.alreadyRunning,
    );
    expect(state().isRunning, isFalse);
    expect(plugins.calls, isEmpty);
  });

  test('downloaded-only mode refuses, touching nothing', () async {
    await AppSettingsService(db).setDownloadedOnlyMode(true);
    expect(
      await controller().start(const LibraryUpdateRequest.library()),
      LibraryUpdateStart.downloadedOnly,
    );
    expect(plugins.calls, isEmpty);
  });

  test('cancel from the notification stops before the next novel', () async {
    await controller().start(const LibraryUpdateRequest.library());
    await settle();
    expect(foreground.cancelHandler, isNotNull);
    foreground.cancelHandler!();
    await settle();
    expect(state().cancelling, isTrue);
    plugins.release();
    await settle();
    expect(state().isRunning, isFalse);
    expect(plugins.calls, hasLength(1));
  });

  test('a watched update stays quiet; one left behind announces', () async {
    // The first novel fails; a watched update reports it on screen only.
    plugins.release();
    inForeground = true;
    await controller().start(const LibraryUpdateRequest.library());
    await settle();
    expect(notifications.sweepFailures, isEmpty);

    // Same update, user gone: the failure is worth a notification. Make
    // one novel fail by removing its source answer.
    inForeground = false;
    await db
        .into(db.novels)
        .insert(
          NovelsCompanion.insert(
            sourceId: 'missing',
            url: 'https://x.test/c',
            title: 'c',
            inLibrary: const Value(true),
          ),
        );
    plugins.calls.clear();
    final failing = _FailingFor({'https://x.test/c'}, plugins);
    container.dispose();
    container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        notificationServiceProvider.overrideWithValue(notifications),
        libraryUpdateForegroundServiceProvider.overrideWithValue(foreground),
        appInForegroundProvider.overrideWithValue(() => inForeground),
        libraryRefreshServiceProvider.overrideWith(
          (ref) async => LibraryRefreshService(
            db: db,
            service: failing,
            settings: AppSettingsService(db),
            notifications: notifications,
          ),
        ),
      ],
    );
    await controller().start(const LibraryUpdateRequest.library());
    await settle();
    expect(notifications.sweepFailures, [1]);
  });

  test('a double tap starts ONE update and keeps its state', () async {
    // Both calls go through the same frame: before the first await of the
    // first, the second must already see a running update.
    final first = controller().start(const LibraryUpdateRequest.library());
    final second = controller().start(const LibraryUpdateRequest.library());
    expect(await second, LibraryUpdateStart.alreadyRunning);
    expect(await first, LibraryUpdateStart.started);
    await settle();
    // The refused start must not have reset the running one's state.
    expect(state().isRunning, isTrue);
    plugins.release();
    await settle();
    expect(plugins.calls, hasLength(2));
  });

  test('cancel while still starting is honoured', () async {
    final started = controller().start(const LibraryUpdateRequest.library());
    // Starting: the running state is already up, the lease not yet taken.
    expect(state().isRunning, isTrue);
    await controller().cancel();
    await started;
    await settle();
    expect(plugins.calls, isEmpty);
    expect(state().isRunning, isFalse);
  });

  test('a finished update records how it went', () async {
    plugins.release();
    await controller().start(const LibraryUpdateRequest.library());
    await settle();
    final outcome = state().lastOutcome;
    expect(outcome, isNotNull);
    expect(outcome!.failed, 0);
    expect(outcome.cancelled, isFalse);
    // Watched (in foreground) and clean: nothing worth a snackbar.
    expect(outcome.worthTelling, isFalse);
  });

  test('every novel skipped by smart update: the user is told', () async {
    // The report from the phone: refresh did "nothing". Default rules,
    // every novel has unread chapters — so nothing was checked at all.
    await AppSettingsService(db).setSmartUpdateRules(SmartUpdateRule.defaults);
    for (final n in await db.select(db.novels).get()) {
      await db
          .into(db.chapters)
          .insert(
            ChaptersCompanion.insert(
              novelId: n.id,
              url: '${n.url}/1',
              name: 'unread',
            ),
          );
    }
    await controller().start(const LibraryUpdateRequest.library());
    await settle();
    final outcome = state().lastOutcome!;
    expect(plugins.calls, isEmpty);
    expect(outcome.checked, 0);
    expect(outcome.skipped, 2);
    expect(outcome.allSkipped, isTrue);
    expect(outcome.worthTelling, isTrue);
    // Nothing to check, so no notification flashed up either.
    expect(foreground.shown, isEmpty);
  });

  test('worthTelling: failures the user was not told about', () {
    const watched = LibraryUpdateOutcome(
      failed: 2,
      cancelled: false,
      crashed: false,
      announced: false,
    );
    expect(watched.worthTelling, isTrue);
    expect(
      const LibraryUpdateOutcome(
        failed: 2,
        cancelled: false,
        crashed: false,
        announced: true,
      ).worthTelling,
      isFalse,
      reason: 'already told by notification',
    );
    expect(
      const LibraryUpdateOutcome(
        failed: 2,
        cancelled: true,
        crashed: false,
        announced: false,
      ).worthTelling,
      isFalse,
      reason: 'the user stopped it',
    );
  });

  group('background job', () {
    test('defers (retry) while another update holds the lease', () async {
      final other = UpdateLease(db);
      expect(await other.acquire(), isTrue);
      final ok = await runBackgroundLibraryUpdate(container: container);
      expect(ok, isFalse, reason: 'WorkManager should retry later');
      expect(plugins.calls, isEmpty);
    });

    test('runs when the lease is free', () async {
      plugins.release();
      final ok = await runBackgroundLibraryUpdate(container: container);
      expect(ok, isTrue);
      expect(plugins.calls, hasLength(2));
    });
  });
}

/// Fails for [urls], answers the rest through [inner].
class _FailingFor implements PluginService {
  _FailingFor(this.urls, this.inner);

  final Set<String> urls;
  final PluginService inner;

  @override
  Future<Map<String, dynamic>> getNovelDetails(String sourceId, String url) {
    if (urls.contains(url)) throw Exception('source down');
    return inner.getNovelDetails(sourceId, url);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName} not faked');
}
