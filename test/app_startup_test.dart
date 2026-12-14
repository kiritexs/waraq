// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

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
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:novel/app.dart';
import 'package:novel/core/database/database.dart';
import 'package:novel/core/database/database_provider.dart';
import 'package:novel/core/settings/app_settings_service.dart';
import 'package:novel/core/settings/update_preferences.dart';
import 'package:novel/core/notifications/notification_service.dart';
import 'package:novel/features/updates/data/update_scheduler.dart';
import 'package:novel/features/updates/ui/updates_screen.dart';

import 'support/fake_notification_service.dart';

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
  late FakeNotificationService notifications;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    scheduler = _RecordingScheduler();
    notifications = FakeNotificationService();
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
          notificationServiceProvider.overrideWithValue(notifications),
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

  testWidgets('startup brings the notification service up', (tester) async {
    // The regression this exists for: `init()` had exactly two callers —
    // the onboarding step (once per install) and the background worker
    // (a DIFFERENT container). So in the foreground app `_ready` stayed
    // false and every post method returned early, while Settings showed
    // the switches on and the permission granted. The background sweep
    // still worked, which is exactly what hid it.
    await launch(tester);
    expect(
      notifications.initialised,
      isTrue,
      reason: 'notifications are inert — nothing called init()',
    );
    await unmount(tester);
  });

  testWidgets('startup wires notification taps to the router', (tester) async {
    // The regression this exists for: `init()` was called with no tap
    // handler, so every payload the app attached went nowhere — a tap on
    // "3 new chapters" opened the app on whatever tab it was last on.
    await launch(tester);
    final onTap = notifications.onTap;
    expect(onTap, isNotNull, reason: 'init() got no tap handler');
    onTap!('{"type":"updates"}');
    // Not pumpAndSettle: Updates shows a spinner until its stream emits,
    // and the question here is only whether the tap got there.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(UpdatesScreen), findsOneWidget);
    await unmount(tester);
  });
}
