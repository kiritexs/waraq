// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// The Android side of a library update the user started: keeps the
// process alive once they leave the app, and is the update's progress
// notification, with a Cancel action that comes back here.
//
// Android only, like the download service it shares a base with
// (`KeepAliveService.kt`). Elsewhere every call is a no-op and the update
// simply runs while the app is open.

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../../core/utils/logger.dart';

/// Talks to `LibraryUpdateService.kt`.
class LibraryUpdateForegroundService {
  const LibraryUpdateForegroundService();

  static const MethodChannel _channel = MethodChannel(
    'app.waraq.reader/library_update',
  );

  static bool get _supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// Raises the service, or updates its notification when already up.
  Future<void> show({
    required String title,
    required String text,
    required int done,
    required int total,
    required String cancelLabel,
    required String channelName,
  }) => _invoke('start', {
    'title': title,
    'text': text,
    'done': done,
    'total': total,
    'cancelLabel': cancelLabel,
    'channelName': channelName,
  });

  Future<void> stop() => _invoke('stop', null);

  /// Called when the notification's Cancel is tapped. Null stops
  /// listening.
  void onCancel(VoidCallback? handler) {
    if (!_supported) return;
    _channel.setMethodCallHandler(
      handler == null
          ? null
          : (call) async {
              if (call.method == 'cancelRequested') handler();
            },
    );
  }

  Future<void> _invoke(String method, Map<String, Object?>? args) async {
    if (!_supported) return;
    try {
      await _channel.invokeMethod<void>(method, args);
    } catch (e) {
      // Never let this fail an update: without the service the update
      // still runs, it just may be frozen if the user leaves the app.
      log.w('[updates] foreground service $method failed: $e');
    }
  }
}
