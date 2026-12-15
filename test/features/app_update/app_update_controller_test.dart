// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// The app updater's choices, with a fake updater: what is offered, what
// stays silent, what is remembered. Ported from Tilawa's tests.

import 'dart:async';

import 'package:app_self_update/app_self_update.dart' as su;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:novel/core/app_update/app_update_rules.dart';
import 'package:novel/core/app_update/self_updater.dart';
import 'package:novel/core/database/database.dart';
import 'package:novel/core/database/database_provider.dart';
import 'package:novel/core/settings/app_settings_service.dart';
import 'package:novel/features/app_update/data/app_update_controller.dart';

su.UpdateChoice _choice(String version) => su.UpdateChoice(
  su.UpdateRelease(
    version: version,
    files: const {},
    page: Uri.parse('https://github.com/kiritexs/waraq/releases/tag/v$version'),
    notes: 'notes',
  ),
  su.UpdateFile(
    target: 'windows-x64',
    name: 'Waraq-Setup-$version.exe',
    url: Uri.parse('https://example.test/Waraq-Setup-$version.exe'),
    sha256: '00',
    size: 100,
  ),
);

class _FakeUpdater extends SelfUpdater {
  _FakeUpdater() : super(quit: () async {}, publicKeys: const ['k']);

  su.UpdateChoice? offer;
  Object? checkError;
  Object? updateError;
  String? unverified;
  String? lastSkipped;
  int checks = 0;
  int updates = 0;

  @override
  Future<String> appVersion() async => '0.1.0';

  @override
  Future<su.UpdateChoice?> check({String? skipped}) async {
    checks++;
    lastSkipped = skipped;
    if (gate case final g?) await g.future;
    if (checkError case final e?) throw e;
    final o = offer;
    if (o != null && o.release.version == skipped) return null;
    return o;
  }

  @override
  String? get unverifiedVersion => unverified;

  int settingsOpened = 0;

  @override
  Future<bool> openInstallSettings() async {
    settingsOpened++;
    return true;
  }

  /// Holds the next check until released.
  Completer<void>? gate;

  @override
  Future<su.InstallStart> update(
    su.UpdateChoice choice, {
    bool byHand = false,
    void Function(int got, int total)? onProgress,
  }) async {
    updates++;
    if (updateError case final e?) throw e;
    onProgress?.call(50, 100);
    onProgress?.call(100, 100);
    return su.InstallStart.started;
  }
}

void main() {
  late AppDatabase db;
  late _FakeUpdater updater;
  late ProviderContainer c;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    updater = _FakeUpdater();
    c = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        selfUpdaterProvider.overrideWithValue(updater),
      ],
    );
  });
  tearDown(() async {
    c.dispose();
    await db.close();
  });

  AppUpdateController ctl() => c.read(appUpdateProvider.notifier);
  AppUpdateState state() => c.read(appUpdateProvider);
  AppSettingsService settings() => c.read(appSettingsServiceProvider);

  test('a newer release is offered, and the check is remembered', () async {
    updater.offer = _choice('0.2.0');
    await ctl().check();
    expect(state().stage, AppUpdateStage.available);
    expect(state().release?.version, '0.2.0');
    expect(state().offer, isTrue);
    expect(await settings().getAppUpdateLastCheck(), greaterThan(0));
  });

  test('nothing newer: up to date', () async {
    await ctl().check(manual: true);
    expect(state().stage, AppUpdateStage.upToDate);
    expect(state().release, isNull);
  });

  test('the check on its own fails silently; Check now says why', () async {
    updater.checkError = const su.UpdateFailure(
      su.UpdateStage.check,
      'offline',
    );
    await ctl().check();
    expect(state().stage, AppUpdateStage.idle);
    expect(state().problem, isNull);
    await ctl().check(manual: true);
    expect(state().stage, AppUpdateStage.failed);
    expect(state().problem, AppUpdateProblem.offline);
  });

  test('a rate limit is not "offline"', () {
    expect(
      AppUpdateController.problemOf(
        const su.UpdateFailure(su.UpdateStage.check, 'rate', httpStatus: 403),
      ),
      AppUpdateProblem.other,
    );
  });

  test(
    'no trusted key: Check now says updates are off, never up to date',
    () async {
      updater.checkError = const AppUpdatesOff();
      await ctl().check(manual: true);
      expect(state().stage, AppUpdateStage.failed);
      expect(state().problem, AppUpdateProblem.off);
    },
  );

  test(
    'a release no key verifies is never offered; said after Check now',
    () async {
      updater.unverified = '0.3.0';
      await ctl().check();
      expect(state().release, isNull);
      expect(state().problem, isNull);
      await ctl().check(manual: true);
      expect(state().problem, AppUpdateProblem.cantVerify);
      expect(state().release, isNull);
    },
  );

  test('a skipped version is not offered again by the daily check', () async {
    updater.offer = _choice('0.2.0');
    await ctl().check();
    await ctl().skip();
    expect(await settings().getAppUpdateSkipped(), '0.2.0');
    expect(state().release, isNull);
    await ctl().check();
    expect(updater.lastSkipped, '0.2.0');
    expect(state().release, isNull);
    // Check now still offers it.
    await ctl().check(manual: true);
    expect(state().release?.version, '0.2.0');
  });

  test('Later hides the offer until the next check', () async {
    updater.offer = _choice('0.2.0');
    await ctl().check();
    ctl().later();
    expect(state().offer, isFalse);
    await ctl().check();
    expect(state().offer, isTrue);
  });

  test('Update reports progress and returns to the offer', () async {
    updater.offer = _choice('0.2.0');
    await ctl().check();
    final seen = <double?>[];
    c.listen(appUpdateProvider, (_, next) => seen.add(next.progress));
    await ctl().update();
    expect(updater.updates, 1);
    expect(seen, containsAll(<double>[0.5, 1.0]));
    expect(state().stage, AppUpdateStage.available);
  });

  test('a file that fails its checks is "unverified"', () async {
    updater.offer = _choice('0.2.0');
    await ctl().check();
    updater.updateError = const su.UpdateFailure(su.UpdateStage.sha256, 'bad');
    await ctl().update();
    expect(state().stage, AppUpdateStage.failed);
    expect(state().problem, AppUpdateProblem.unverified);
  });

  test('Android without the install permission says so', () async {
    updater.offer = _choice('0.2.0');
    await ctl().check();
    updater.updateError = const InstallPermissionNeeded();
    await ctl().update();
    expect(state().problem, AppUpdateProblem.needsPermission);
  });

  test('the offer stays while it looks again (no second toast)', () async {
    updater.offer = _choice('0.2.0');
    await ctl().check();
    final seen = <String?>[];
    c.listen(appUpdateProvider, (_, next) => seen.add(next.release?.version));
    await ctl().check();
    expect(seen, everyElement('0.2.0'));
  });

  test('after Open settings, the next tap is Update again', () async {
    updater.offer = _choice('0.2.0');
    await ctl().check();
    updater.updateError = const InstallPermissionNeeded();
    await ctl().update();
    expect(state().problem, AppUpdateProblem.needsPermission);
    await ctl().openInstallSettings();
    expect(updater.settingsOpened, 1);
    expect(state().problem, isNull);
    expect(state().stage, AppUpdateStage.available);
    updater.updateError = null;
    await ctl().update();
    expect(updater.updates, 2);
  });

  test('Check now during a check on its own reports its own answer', () async {
    updater.gate = Completer<void>();
    final silent = ctl().check();
    await Future<void>.delayed(Duration.zero);
    updater.checkError = const su.UpdateFailure(su.UpdateStage.check, 'down');
    final manual = ctl().check(manual: true);
    updater.gate!.complete();
    updater.gate = null;
    await silent;
    await manual;
    expect(updater.checks, 2);
    expect(state().problem, AppUpdateProblem.offline);
  });

  group('the check on its own', () {
    test('runs when on and due', () async {
      await ctl().checkIfDue();
      expect(updater.checks, 1);
    });

    test('not when switched off', () async {
      await settings().setAppUpdateAutoCheck(false);
      await ctl().checkIfDue();
      expect(updater.checks, 0);
    });

    test('not again within a day', () async {
      await settings().setAppUpdateLastCheck(
        DateTime.now().millisecondsSinceEpoch,
      );
      await ctl().checkIfDue();
      expect(updater.checks, 0);
    });
  });

  test('due: never checked, or a day has passed', () {
    final now = DateTime(2026, 12, 15, 12);
    expect(appUpdateCheckDue(now, 0), isTrue);
    expect(
      appUpdateCheckDue(
        now,
        now.subtract(const Duration(hours: 23)).millisecondsSinceEpoch,
      ),
      isFalse,
    );
    expect(
      appUpdateCheckDue(
        now,
        now.subtract(const Duration(hours: 24)).millisecondsSinceEpoch,
      ),
      isTrue,
    );
  });

  test(
    'a build with no keys has its updater off, never "up to date"',
    () async {
      final off = SelfUpdater(
        quit: () async {},
        publicKeys: const [],
        version: () async => '0.1.0',
      );
      await expectLater(off.check(), throwsA(isA<AppUpdatesOff>()));
    },
  );
}
