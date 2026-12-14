// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// The headless side of the background library check.
//
// This runs in a Flutter engine the OS started for us: no
// ProviderScope, no open database, no plugin runtime, no widget tree.
//
// It builds those through a plain `ProviderContainer` rather than
// constructing them by hand. That is the whole point: the sweep in the
// background must be assembled the same way as the sweep in the app —
// same Dio with the same interceptors, same plugin worker isolate, same
// cover store. A second hand-rolled construction path would compile
// today and drift the first time any of those gains a dependency, and
// it would drift SILENTLY, in the one code path nobody is watching.
//
// It must not throw. WorkManager reads the returned bool: false marks
// the run failed and schedules a retry with backoff — right for a
// transient failure, wrong for a bug we would then repeat every ten
// minutes.

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:workmanager/workmanager.dart';

import '../../../core/notifications/notification_service.dart';
import '../../../core/settings/app_settings_service.dart';
import '../../../core/utils/logger.dart';
import 'update_scheduler.dart';
import 'updates_providers.dart';

/// Entry point handed to WorkManager. Must be a top-level function with
/// the `@pragma` — the engine looks it up by name, and tree-shaking
/// would otherwise remove something no Dart code appears to call.
@pragma('vm:entry-point')
void updateCallbackDispatcher() {
  Workmanager().executeTask((task, _) async {
    if (task != kLibraryUpdateTask) return true;
    return runBackgroundLibraryUpdate();
  });
}

/// One sweep, in its own container.
///
/// Returns false only for failures worth retrying. A sweep where some
/// sources did not answer is NOT one: the next scheduled run picks them
/// up, and asking WorkManager to retry in ten minutes because one site
/// was down turns a dead source into a battery drain.
Future<bool> runBackgroundLibraryUpdate({ProviderContainer? container}) async {
  WidgetsFlutterBinding.ensureInitialized();

  final owned = container == null;
  final c = container ?? ProviderContainer();
  try {
    final settings = c.read(appSettingsServiceProvider);

    // Respect the in-app modes here too. Downloaded-only means the user
    // asked the app not to reach the network, and a background job that
    // ignores that is worse than one that never ran — they cannot see
    // it happening in order to argue with it.
    if (await settings.getDownloadedOnlyMode()) return true;

    await c.read(notificationServiceProvider).init();

    final service = await c.read(libraryRefreshServiceProvider.future);
    final result = await service.refreshAll(notify: true);
    if (result.alreadyRunning) {
      // The user started one in the app (or a previous run is still
      // going). Mihon retries rather than skipping the whole interval: the
      // backoff brings this run back in ten minutes, after theirs.
      log.i('[updates] background sweep deferred: an update is running');
      return false;
    }
    log.i(
      '[updates] background sweep: ${result.succeeded} ok, '
      '${result.failed} failed, ${result.skipped} skipped'
      '${result.cancelled ? ', cancelled' : ''}',
    );
    return true;
  } catch (e, st) {
    log.w('[updates] background sweep threw: $e\n$st');
    // A thrown sweep is a real failure — let WorkManager back off and
    // retry rather than waiting a whole interval.
    return false;
  } finally {
    if (owned) {
      // Disposing the container closes the database and tears down the
      // plugin worker isolate through their own onDispose hooks. An
      // undisposed isolate here would outlive the job and keep the
      // process alive, which the OS notices and punishes.
      try {
        c.dispose();
      } catch (_) {}
    }
  }
}
