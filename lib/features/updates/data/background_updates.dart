// Registering the background worker with the OS.
//
// Split from `update_worker.dart` so `main.dart` depends on one small
// function rather than on the sweep and everything it drags in. It is
// also the seam that keeps `Workmanager()` off every non-Android
// platform: the plugin has no binding on Windows or Linux, and calling
// `initialize` there throws on startup — before any error handler the
// app installs is in a position to help.

import 'package:flutter/foundation.dart';
import 'package:workmanager/workmanager.dart';

import '../../../core/utils/logger.dart';
import 'update_scheduler.dart';
import 'update_worker.dart';

/// Registers the headless callback. Call once, before `runApp`.
///
/// Registration is separate from SCHEDULING: this only tells the OS
/// where to find our code when a job fires. Whether any job exists is
/// [syncUpdateSchedule]'s business, and that runs later, once settings
/// are readable.
Future<void> registerBackgroundUpdates() async {
  if (!backgroundUpdatesSupported) return;
  try {
    await Workmanager().initialize(updateCallbackDispatcher);
  } catch (e) {
    // A device that refuses to register background work still runs the
    // app perfectly well — everything the sweep does is also reachable
    // from pull-to-refresh.
    log.w('[updates] background registration failed: $e');
  }
}
