// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// The setup step that asks Android to let Waraq install its own updates:
// it opens Android's page, reads the answer again on return, and never
// blocks.

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:novel/core/app_update/self_updater.dart';
import 'package:novel/features/app_update/data/app_update_controller.dart';
import 'package:novel/features/onboarding/ui/steps/app_updates_step.dart';
import 'package:novel/l10n/app_localizations_delegates.dart';
import 'package:novel/l10n/generated/app_localizations.dart';

final t = lookupAppLocalizations(const Locale('en'));

class _FakeUpdater extends SelfUpdater {
  _FakeUpdater(this.allowed)
    : super(quit: () async {}, publicKeys: const ['k']);

  /// What Android answers now.
  bool? allowed;
  int opened = 0;

  @override
  Future<bool?> installAllowed() async => allowed;

  @override
  Future<bool> openInstallSettings() async {
    opened++;
    return true;
  }
}

Future<void> _pumpStep(WidgetTester tester, _FakeUpdater updater) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [selfUpdaterProvider.overrideWithValue(updater)],
      child: MaterialApp(
        localizationsDelegates: kAppLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: Builder(builder: const AppUpdatesStep().build)),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// Back from Android's settings page.
Future<void> _comeBack(WidgetTester tester) async {
  tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
  tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('says what updates are before asking', (tester) async {
    await _pumpStep(tester, _FakeUpdater(false));
    expect(find.text(t.onboardingAppUpdatesWhatFor), findsOneWidget);
    expect(find.text(t.onboardingAppUpdatesSigned), findsOneWidget);
    expect(find.text(t.onboardingAppUpdatesAllow), findsOneWidget);
    expect(find.text(t.onboardingAppUpdatesDenied), findsNothing);
  });

  testWidgets('Allow opens Android\'s page; allowed there, it says so', (
    tester,
  ) async {
    final updater = _FakeUpdater(false);
    await _pumpStep(tester, updater);

    await tester.tap(find.text(t.onboardingAppUpdatesAllow));
    await tester.pumpAndSettle();
    expect(updater.opened, 1);

    updater.allowed = true;
    await _comeBack(tester);
    expect(find.text(t.onboardingAppUpdatesGranted), findsOneWidget);
    expect(find.text(t.onboardingAppUpdatesAllow), findsNothing);
  });

  testWidgets('back without allowing: it says so and can ask again', (
    tester,
  ) async {
    final updater = _FakeUpdater(false);
    await _pumpStep(tester, updater);

    await tester.tap(find.text(t.onboardingAppUpdatesAllow));
    await tester.pumpAndSettle();
    await _comeBack(tester);

    expect(find.text(t.onboardingAppUpdatesDenied), findsOneWidget);
    await tester.tap(find.text(t.onboardingAppUpdatesAllow));
    await tester.pumpAndSettle();
    expect(updater.opened, 2);
  });

  testWidgets('already allowed: nothing to ask', (tester) async {
    await _pumpStep(tester, _FakeUpdater(true));
    expect(find.text(t.onboardingAppUpdatesGranted), findsOneWidget);
    expect(find.text(t.onboardingAppUpdatesAllow), findsNothing);
  });

  testWidgets('a copy that cannot update itself: no button', (tester) async {
    await _pumpStep(tester, _FakeUpdater(null));
    expect(find.text(t.onboardingAppUpdatesUnavailable), findsOneWidget);
    expect(find.text(t.onboardingAppUpdatesAllow), findsNothing);
  });
}
