// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Whether first-run setup has been completed.
//
// One boolean, deliberately. The alternative — remembering which STEP a
// half-finished run reached — sounds friendlier and is worse: someone
// who backgrounds the app on step three comes back to a wall of setup
// rather than to their library, and the flow is short enough that
// restarting it costs a few taps. Finished or not finished.
//
// The flag is written only when the user reaches the end. A crash
// mid-setup means they see it again, which is the right failure: the
// storage grant may not have been taken, and an app that skipped setup
// because it once got halfway is an app whose downloads silently fail.

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/settings/app_settings_service.dart';

/// `app_settings` key. Absent or 'false' means show onboarding.
const String kOnboardingDoneKey = 'onboarding_done';

class OnboardingService {
  const OnboardingService(this._settings);

  final AppSettingsService _settings;

  Future<bool> isComplete() async =>
      (await _settings.get(kOnboardingDoneKey)) == 'true';

  Future<void> markComplete() => _settings.set(kOnboardingDoneKey, 'true');

  /// Used by the "run setup again" action in Settings, and by tests that
  /// need a fresh-install state without rebuilding the database.
  Future<void> reset() => _settings.set(kOnboardingDoneKey, 'false');

  Stream<bool> watch() =>
      _settings.watch(kOnboardingDoneKey).map((v) => v == 'true');
}

final onboardingServiceProvider = Provider<OnboardingService>(
  (ref) => OnboardingService(ref.watch(appSettingsServiceProvider)),
);

final onboardingCompleteProvider = StreamProvider<bool>(
  (ref) => ref.watch(onboardingServiceProvider).watch(),
);
