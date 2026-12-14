// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Re-applying the background schedule from what is stored.
//
// This function existed, was documented, and was never called by
// anything — the same "defined but not wired in" failure this project
// has hit before. It compiles either way, the settings screen still
// schedules on change, and the only symptom is a user whose setting
// reads "Daily" while nothing ever runs, months later, after Android
// quietly dropped the queue.
//
// The tests below cover the function's own behaviour. The wiring itself
// is covered by `app_startup_test.dart`, because a passing unit test on
// an uncalled function is exactly what let this through.

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:novel/core/database/database.dart';
import 'package:novel/core/settings/app_settings_service.dart';
import 'package:novel/core/settings/update_preferences.dart';
import 'package:novel/features/updates/data/update_scheduler.dart';

class _RecordingScheduler implements UpdateScheduler {
  final List<({AutoUpdateInterval interval, UpdateRestrictions r})> applied =
      [];
  int cancels = 0;

  @override
  Future<void> apply(
    AutoUpdateInterval interval,
    UpdateRestrictions restrictions,
  ) async {
    applied.add((interval: interval, r: restrictions));
  }

  @override
  Future<void> cancel() async => cancels++;
}

/// Throws on everything, standing in for a locked-down OEM build.
class _BrokenScheduler implements UpdateScheduler {
  @override
  Future<void> apply(AutoUpdateInterval i, UpdateRestrictions r) async =>
      throw Exception('scheduling refused');

  @override
  Future<void> cancel() async => throw Exception('scheduling refused');
}

void main() {
  late AppDatabase db;
  late AppSettingsService settings;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    settings = AppSettingsService(db);
  });
  tearDown(() => db.close());

  test('applies exactly what is stored', () async {
    await settings.setAutoUpdateInterval(AutoUpdateInterval.daily);
    await settings.setUpdateWifiOnly(false);
    await settings.setUpdateChargingOnly(true);

    final scheduler = _RecordingScheduler();
    await syncUpdateSchedule(settings: settings, scheduler: scheduler);

    // Skipped entirely off Android, which is where the test host runs
    // for some platforms — assert only where it is supposed to act.
    if (!backgroundUpdatesSupported) {
      expect(scheduler.applied, isEmpty);
      return;
    }
    expect(scheduler.applied.single.interval, AutoUpdateInterval.daily);
    expect(scheduler.applied.single.r.wifiOnly, isFalse);
    expect(scheduler.applied.single.r.chargingOnly, isTrue);
  });

  test('an untouched install syncs the OFF state, not nothing', () async {
    // "Never" still has to reach the scheduler: it is what CANCELS a
    // job left over from before the user turned it off.
    final scheduler = _RecordingScheduler();
    await syncUpdateSchedule(settings: settings, scheduler: scheduler);

    if (!backgroundUpdatesSupported) return;
    expect(scheduler.applied.single.interval, AutoUpdateInterval.never);
  });

  test('a scheduler that throws does not take startup down', () async {
    // This runs inside a post-frame callback at launch. An exception
    // escaping here would surface as an unhandled async error on every
    // cold start of a device whose OEM blocks background work.
    await expectLater(
      syncUpdateSchedule(settings: settings, scheduler: _BrokenScheduler()),
      completes,
    );
  });
}
