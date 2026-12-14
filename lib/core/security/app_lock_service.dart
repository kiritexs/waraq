// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// App lock and secure screen.
//
// WHY A READER NEEDS THIS
// -----------------------
// A library is personal. Some of it may be NSFW (we ship a filter for
// exactly that), and all of it says something about the reader. Two
// separate exposures, which is why these are two separate settings:
//
//   * Someone picking up the unlocked phone       -> app lock
//   * Screenshots, screen recording, and the       -> secure screen
//     thumbnail in the app switcher
//
// Mihon splits them the same way. Neither is on by default: a lock the
// user didn't ask for is an obstacle, not a feature.
//
// SCOPE
// -----
// Secure screen is Android-only. `FLAG_SECURE` is the only mechanism
// that stops screenshots and screen recording, and it has no equivalent
// on iOS or desktop — pretending otherwise with a Flutter-side overlay
// would hide the app-switcher thumbnail while leaving screenshots
// working, which is a worse outcome than an honest "unsupported here".

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';

import '../utils/logger.dart';

/// When the app should demand authentication again.
enum AppLockMode {
  /// Off.
  never,

  /// Every time the app comes back to the foreground.
  immediately,

  /// After a grace period in the background — so switching to a browser
  /// to check something doesn't cost a fingerprint on the way back.
  afterOneMinute,
  afterFiveMinutes;

  static AppLockMode fromKey(String? raw) => switch (raw) {
    'immediately' => AppLockMode.immediately,
    'afterOneMinute' => AppLockMode.afterOneMinute,
    'afterFiveMinutes' => AppLockMode.afterFiveMinutes,
    _ => AppLockMode.never,
  };

  String get key => name;

  /// How long the app may sit in the background before re-locking.
  Duration get grace => switch (this) {
    AppLockMode.never => Duration.zero,
    AppLockMode.immediately => Duration.zero,
    AppLockMode.afterOneMinute => const Duration(minutes: 1),
    AppLockMode.afterFiveMinutes => const Duration(minutes: 5),
  };
}

/// Wraps the platform pieces so callers (and tests) never touch
/// `local_auth` or a MethodChannel directly.
class AppLockService {
  AppLockService({LocalAuthentication? auth, MethodChannel? secureChannel})
    : _auth = auth ?? LocalAuthentication(),
      _secureChannel =
          secureChannel ??
          const MethodChannel('app.waraq.reader/secure_screen');

  final LocalAuthentication _auth;
  final MethodChannel _secureChannel;

  /// Whether this device can actually authenticate.
  ///
  /// Checked before OFFERING the setting, not just before using it —
  /// a lock toggle on a device with no enrolled credential would switch
  /// on and then never be able to unlock, locking the user out of their
  /// own library with no escape short of reinstalling.
  ///
  /// `isDeviceSupported()` alone is the right test: it covers a device
  /// PIN or pattern as well as biometrics, and we accept either. Also
  /// requiring `canCheckBiometrics` would wrongly refuse a phone whose
  /// owner uses a PIN and no fingerprint.
  Future<bool> canAuthenticate() async {
    try {
      return await _auth.isDeviceSupported();
    } catch (e) {
      log.w('[lock] availability check failed: $e');
      return false;
    }
  }

  /// Prompts for biometrics (or the device credential as a fallback).
  ///
  /// Returns false on any failure, including the user cancelling. The
  /// caller keeps the app locked on false — failing CLOSED is the only
  /// safe direction for an authentication check.
  Future<bool> authenticate(String reason) async {
    try {
      return await _auth.authenticate(
        localizedReason: reason,
        // Device PIN/pattern is allowed: biometrics fail for ordinary
        // physical reasons (wet hands, a cut finger), and locking
        // someone out of their own library over that is unacceptable.
        biometricOnly: false,
        // Survive the OS backgrounding us to show the prompt — without
        // this, the auth is abandoned the moment the sheet appears on
        // some devices.
        persistAcrossBackgrounding: true,
      );
    } catch (e) {
      log.w('[lock] authentication failed: $e');
      return false;
    }
  }

  /// Turns `FLAG_SECURE` on or off. No-op off Android.
  Future<void> setSecureScreen(bool enabled) async {
    if (defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await _secureChannel.invokeMethod<void>('setSecure', {
        'enabled': enabled,
      });
    } catch (e) {
      // Best-effort: a privacy nicety must never crash startup.
      log.w('[lock] secure screen unavailable: $e');
    }
  }

  /// Whether the secure-screen setting is meaningful on this platform,
  /// so the UI can hide a toggle that would do nothing.
  static bool get secureScreenSupported =>
      defaultTargetPlatform == TargetPlatform.android;
}

/// Decides whether a RETURNING app should demand authentication again.
///
/// Pure so the grace-period logic is testable without a clock or a
/// biometric sensor — the two things hardest to exercise in a test and
/// easiest to get subtly wrong.
///
/// Null [backgroundedAt] means the app never actually went to the
/// background, so there is nothing to re-lock from — it returns false.
/// The COLD-START lock is a separate decision made by the gate when it
/// first reads the mode; folding it in here by treating null as "lock"
/// is what caused an unlock loop: the biometric prompt pauses the host
/// activity on most Android builds, so the gate would re-lock the
/// instant the user authenticated.
bool shouldRelock({
  required AppLockMode mode,
  required DateTime? backgroundedAt,
  required DateTime now,
}) {
  if (mode == AppLockMode.never) return false;
  if (backgroundedAt == null) return false;
  return now.difference(backgroundedAt) >= mode.grace;
}
