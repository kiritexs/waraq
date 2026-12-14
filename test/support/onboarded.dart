// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Puts a test database into the state of an app that has already been
// set up.
//
// First-run setup renders INSTEAD of the app until it is finished, so
// without this every test that pumps `NovelApp` lands on the setup flow
// and fails looking for a library it cannot reach. That is the gate
// working correctly; it just means "a normal running app" is now a
// state tests have to ask for rather than get by default.
//
// Deliberately NOT folded into `AppDatabase.forTesting`: a database
// that silently pretends setup is done would also hide the gate from
// the tests that exist to check it.

import 'package:novel/core/database/database.dart';
import 'package:novel/core/settings/app_settings_service.dart';
import 'package:novel/features/onboarding/data/onboarding_service.dart';

/// Marks first-run setup complete, so pumping the app lands on Library.
Future<void> seedOnboarded(AppDatabase db) =>
    OnboardingService(AppSettingsService(db)).markComplete();
