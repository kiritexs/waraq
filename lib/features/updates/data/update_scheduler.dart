// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Background library checks.
//
// WHY WORKMANAGER AND NOT A TIMER
// -------------------------------
// A Dart `Timer` dies with the process, and Android kills the process
// aggressively. The only thing that survives is work handed to the OS
// scheduler, which is what WorkManager is — and handing it over means
// accepting its terms: a 15-minute minimum period, batching with other
// apps' work, and no guarantee about the exact moment. The settings
// copy says so rather than implying a promise the platform will break.
//
// RESTRICTIONS ARE CONSTRAINTS, NOT CHECKS
// ----------------------------------------
// "Only on Wi-Fi" is handed to the scheduler as a constraint, so the
// work is never STARTED off Wi-Fi. The alternative — waking up and
// checking connectivity ourselves — still costs a wakeup, and on a
// metered connection a partially-started sweep can still have issued
// requests before it notices. Same reasoning as Mihon's.
//
// WHAT RUNS IN THE CALLBACK
// -------------------------
// The headless entry point gets a FRESH Flutter engine with no
// ProviderScope, no open database and no plugin runtime. Everything the
// sweep needs is therefore constructed from scratch inside it and
// disposed at the end — treating it like a second, short-lived app
// rather than like a background thread of the running one, because
// that is what it is.

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:workmanager/workmanager.dart';

import '../../../core/notifications/notification_service.dart';
import '../../../core/settings/app_settings_service.dart';
import '../../../core/settings/update_preferences.dart';
import '../../../core/utils/logger.dart';
import '../../../l10n/generated/app_localizations.dart';

/// One unique name, so rescheduling REPLACES rather than stacking.
const String kLibraryUpdateTask = 'waraq.libraryUpdate';

/// Flex window handed to WorkManager, mirroring Mihon's 10 minutes: it
/// lets the OS batch our check with other work instead of waking the
/// device for us alone.
const Duration kUpdateFlex = Duration(minutes: 10);

/// Builds the constraint set for [restrictions].
///
/// `requiresBatteryNotLow` is unconditional. A library check is never
/// urgent enough to run on a nearly-flat battery, and a user who finds
/// their phone died overnight because of a chapter check will disable
/// the feature and never turn it back on.
Constraints buildUpdateConstraints(UpdateRestrictions restrictions) {
  return Constraints(
    networkType: restrictions.wifiOnly
        ? NetworkType.unmetered
        : NetworkType.connected,
    requiresCharging: restrictions.chargingOnly,
    requiresBatteryNotLow: true,
  );
}

/// Schedules, reschedules and cancels the periodic library check.
///
/// Abstract so the settings screen can be tested without a platform
/// channel — every call here crosses to native.
abstract class UpdateScheduler {
  Future<void> apply(AutoUpdateInterval interval, UpdateRestrictions r);

  Future<void> cancel();
}

class WorkManagerUpdateScheduler implements UpdateScheduler {
  const WorkManagerUpdateScheduler({required this.notificationStrings});

  /// The foreground notification's title and text, in the app's language.
  /// Without the text WorkManager shows its own English default.
  final Future<({String title, String text})> Function() notificationStrings;

  @override
  Future<void> apply(
    AutoUpdateInterval interval,
    UpdateRestrictions restrictions,
  ) async {
    final period = interval.period;
    if (period == null) return cancel();
    try {
      final strings = await notificationStrings();
      await Workmanager().registerPeriodicTask(
        kLibraryUpdateTask,
        kLibraryUpdateTask,
        frequency: period,
        flexInterval: kUpdateFlex,
        constraints: buildUpdateConstraints(restrictions),
        // UPDATE, not KEEP: changing the interval or the restrictions
        // has to take effect. KEEP would silently ignore every change
        // after the first, and the setting would appear to do nothing.
        existingWorkPolicy: ExistingPeriodicWorkPolicy.update,
        backoffPolicy: BackoffPolicy.linear,
        backoffPolicyDelay: const Duration(minutes: 10),
        // A foreground service, as Mihon's worker is: WorkManager stops a
        // plain worker after 10 minutes, and a big library takes longer.
        // Same channel and id as the progress notification the update
        // posts, so that notification takes this one's place at once.
        // On Android 12+ the OS may refuse to promote a worker started in
        // the background; the plugin then runs it as a plain worker.
        foregroundServiceConfig: ForegroundServiceConfig(
          notificationTitle: strings.title,
          notificationText: strings.text,
          notificationChannelId: NotificationChannels.progress,
          notificationChannelName: strings.title,
          notificationId: NotificationIds.librarySweepProgress,
        ),
      );
    } catch (e) {
      // Scheduling is unavailable on desktop and can fail on locked-down
      // OEM builds. The in-app path still works; nothing else should
      // break because the OS declined.
      log.w('[updates] could not schedule background check: $e');
    }
  }

  @override
  Future<void> cancel() async {
    try {
      await Workmanager().cancelByUniqueName(kLibraryUpdateTask);
    } catch (e) {
      log.w('[updates] could not cancel background check: $e');
    }
  }
}

class NoopUpdateScheduler implements UpdateScheduler {
  const NoopUpdateScheduler();

  @override
  Future<void> apply(AutoUpdateInterval interval, UpdateRestrictions r) async {}

  @override
  Future<void> cancel() async {}
}

final updateSchedulerProvider = Provider<UpdateScheduler>((ref) {
  // Android only. iOS background fetch has different semantics and no
  // constraint model worth pretending to support, and desktop has no
  // scheduler at all — offering the setting there would be a switch
  // that does nothing.
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
    final settings = ref.watch(appSettingsServiceProvider);
    return WorkManagerUpdateScheduler(
      notificationStrings: () async {
        final t = lookupAppLocalizations(
          await resolveNotificationLocale(settings),
        );
        return (
          title: t.notificationChannelProgress,
          text: t.libraryUpdateStarted,
        );
      },
    );
  }
  return const NoopUpdateScheduler();
});

/// True where the setting is worth showing at all.
bool get backgroundUpdatesSupported =>
    !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

/// Re-applies the schedule from the stored settings.
///
/// Called at startup as well as on change, because WorkManager's queue
/// does not survive every app-data clear or OEM "optimisation", and a
/// schedule the user set months ago should not quietly stop existing.
/// Takes its dependencies rather than a `Ref`, so it can be called from
/// a widget (`WidgetRef`), a container (`Ref`) or a test with no
/// Riverpod at all — the previous `Ref` signature was one of the
/// reasons this went unwired.
Future<void> syncUpdateSchedule({
  required AppSettingsService settings,
  required UpdateScheduler scheduler,
}) async {
  if (!backgroundUpdatesSupported) return;
  try {
    final interval = await settings.getAutoUpdateInterval();
    final restrictions = await settings.getUpdateRestrictions();
    await scheduler.apply(interval, restrictions);
  } catch (e) {
    log.w('[updates] schedule sync failed: $e');
  }
}
