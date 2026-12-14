// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Full-screen reading — hiding the system status and navigation bars.
//
// WHY THIS IS NOT `SystemChrome.setEnabledSystemUIMode`
// ----------------------------------------------------
// The obvious call is
// `SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky)`,
// and on this app it produces a BLACK BAR where the status bar was.
//
// Flutter's `PlatformPlugin` takes the legacy path for every mode except
// `edgeToEdge`. It first calls `disableEdgeToEdge()` —
// `WindowCompat.setDecorFitsSystemWindows(window, true)` — so the window
// stops drawing underneath the bars. Then it applies
// `View.SYSTEM_UI_FLAG_IMMERSIVE_STICKY` and friends, which that same
// file documents as ignored:
//
//   "If the Flutter Android app targets Android SDK 16 (API 36) or
//    later, then the Android system will ignore this value."
//
// Waraq targets API 36. So the request to hide is dropped, the window
// shrinks back inside the insets anyway, and the strip the status bar
// occupies renders as the window background — black.
//
// Mihon drives the bars through `WindowInsetsControllerCompat` instead,
// which is the supported API and is not deprecated. That is what the
// `app.waraq.reader/immersive` channel does, and why this goes through
// a channel rather than the framework.
//
// Android only. iOS has no equivalent worth faking — its home indicator
// dims on its own — and desktop has no system bars to hide.

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../../core/utils/logger.dart';

const MethodChannel _channel = MethodChannel('app.waraq.reader/immersive');

/// Whether this platform can hide its system bars for reading.
bool get immersiveModeSupported =>
    !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

/// Hides ([enabled]) or restores the system bars.
///
/// Swallows platform failures: full screen is a comfort, and a reader
/// that refuses to open because a window flag would not apply is a far
/// worse bug than one that reads with the clock visible.
Future<void> setImmersiveMode(bool enabled) async {
  if (!immersiveModeSupported) return;
  try {
    await _channel.invokeMethod<void>('setImmersive', {'enabled': enabled});
  } catch (e) {
    if (kDebugMode) log.w('[reader] immersive mode unavailable: $e');
  }
}
