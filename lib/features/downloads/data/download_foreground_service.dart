// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Keeps the OS from freezing the app while the download queue drains.
//
// Downloads are ordinary Futures on the Dart isolate. Once the activity
// stops, Android treats the process as cached and suspends it — from
// Android 12 generally, and much sooner on MIUI. Every deadline in the
// pipeline then expires while frozen, so returning to the app produced a
// wall of "timed out" failures for chapters that had been fetching fine.
//
// This does NOT move the work anywhere. It raises the process's priority
// for the duration, which is the whole of the problem.
//
// Android only. Desktop has no such lifecycle, and iOS does not grant
// arbitrary background execution at all — there the calls are no-ops and
// the queue behaves as it always has.

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../../core/utils/logger.dart';

/// Talks to `DownloadForegroundService.kt`. Hand-rolled over one method
/// channel rather than a foreground-task package — three commands do not
/// justify a dependency that would own the app's lifecycle.
class DownloadForegroundService {
  const DownloadForegroundService();

  static const MethodChannel _channel = MethodChannel(
    'app.waraq.reader/download_service',
  );

  static bool get _supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// Raises the service, or refreshes its notification when already up.
  ///
  /// Safe to call repeatedly: the platform side treats `start` on a
  /// running service as an update, which is what the per-chapter progress
  /// text needs.
  Future<void> start(String text) => _invoke('start', text);

  Future<void> update(String text) => _invoke('update', text);

  Future<void> stop() => _invoke('stop', null);

  Future<void> _invoke(String method, String? text) async {
    if (!_supported) return;
    try {
      await _channel.invokeMethod<void>(method, {
        if (text != null) 'text': text,
      });
    } catch (e) {
      // Never let this fail a download. A missing service means the
      // process may be frozen in the background — exactly what the queue
      // already had to cope with before this existed.
      log.w('[downloads] foreground service $method failed: $e');
    }
  }
}
