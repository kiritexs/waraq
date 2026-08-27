// What launching the app actually sets in motion.
//
// Every item here is fire-and-forget work kicked off from a post-frame
// callback, and every one of them has the same failure mode: it stops
// being called and NOTHING breaks. No exception, no failing test, no
// visible symptom until months later when someone notices a feature
// quietly stopped working. Two of these have already been shipped
// unwired.
//
// So these tests assert the CALL, not the behaviour — the behaviour is
// covered where it lives.

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:novel/app.dart';
import 'package:novel/core/database/database.dart';
import 'package:novel/core/database/database_provider.dart';
import 'package:novel/core/settings/app_settings_service.dart';
import 'package:novel/core/settings/update_preferences.dart';
import 'package:novel/features/updates/data/update_scheduler.dart';

import 'support/onboarded.dart';

class _RecordingScheduler implements UpdateScheduler {
  final List<AutoUpdateInterval> applied = [];
  int cancels = 0;

  @override
  Future<void> apply(AutoUpdateInterval i, UpdateRestrictions r) async =>
      applied.add(i);

  @override
  Future<void> cancel() async => cancels++;
}

void main() {
  late AppDatabase db;
  late _RecordingScheduler scheduler;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    scheduler = _RecordingScheduler();
  });
  tearDown(() => db.close());

  Future<void> launch(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1200, 2700);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    await seedOnboarded(db);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          updateSchedulerProvider.overrideWithValue(scheduler),
        ],
        child: const NovelApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> unmount(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
  }

  testWidgets('startup re-applies the stored background schedule', (
    tester,
  ) async {
    // The regression this exists for: `syncUpdateSchedule` was written,
    // documented as "called at startup", and called by nothing. The
    // settings screen still scheduled on change, so the feature looked
    // fine — until Android dropped the queue and nothing re-created it.
    await AppSettingsService(
      db,
    ).setAutoUpdateInterval(AutoUpdateInterval.daily);
    await launch(tester);

    if (!backgroundUpdatesSupported) {
      // Nothing to schedule off Android, and claiming otherwise would
      // make this test lie on other platforms.
      expect(scheduler.applied, isEmpty);
      await unmount(tester);
      return;
    }
    expect(
      scheduler.applied,
      contains(AutoUpdateInterval.daily),
      reason: 'the stored schedule was never re-applied at launch',
    );
    await unmount(tester);
  });

  testWidgets('a launch with no schedule set still syncs the OFF state', (
    tester,
  ) async {
    // "Never" reaching the scheduler is what cancels a leftover job.
    await launch(tester);
    if (!backgroundUpdatesSupported) {
      await unmount(tester);
      return;
    }
    expect(scheduler.applied, contains(AutoUpdateInterval.never));
    await unmount(tester);
  });
}
