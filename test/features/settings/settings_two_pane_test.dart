// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Settings on a wide window: the categories and the open page side by
// side (UI/UX batch 2, decision 1). Narrow windows keep one page at a
// time, routed as before.
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:novel/core/database/database.dart';
import 'package:novel/core/database/database_provider.dart';
import 'package:novel/features/settings/ui/settings_appearance_screen.dart';
import 'package:novel/features/settings/ui/settings_content_screen.dart';
import 'package:novel/features/settings/ui/settings_screen.dart';
import 'package:novel/l10n/app_localizations_delegates.dart';
import 'package:novel/l10n/generated/app_localizations.dart';

Future<void> _pump(
  WidgetTester tester,
  Size size, {
  String initial = '/more/settings',
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final db = AppDatabase.forTesting(NativeDatabase.memory());
  addTearDown(db.close);
  final router = GoRouter(
    initialLocation: initial,
    routes: [
      GoRoute(
        path: '/more',
        builder: (_, _) => const Scaffold(body: Text('home')),
        routes: [
          GoRoute(
            path: 'settings',
            builder: (_, _) => const SettingsScreen(),
            routes: [
              GoRoute(
                path: 'content',
                builder: (_, _) => const SettingsScreen(section: 'content'),
              ),
            ],
          ),
        ],
      ),
    ],
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [databaseProvider.overrideWithValue(db)],
      child: MaterialApp.router(
        routerConfig: router,
        localizationsDelegates: kAppLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _settle(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('wide: list and the first page side by side', (tester) async {
    await _pump(tester, const Size(1280, 800));
    expect(find.text('Settings'), findsOneWidget);
    expect(find.byType(SettingsAppearanceScreen), findsOneWidget);
    // The page beside the list has no back arrow of its own; the list's
    // bar is the way out.
    expect(
      find.descendant(
        of: find.byType(SettingsAppearanceScreen),
        matching: find.byType(BackButton),
      ),
      findsNothing,
    );
    await _settle(tester);
  });

  testWidgets('wide: picking a category swaps the page in place', (
    tester,
  ) async {
    await _pump(tester, const Size(1280, 800));
    await tester.tap(find.text('Content'));
    await tester.pumpAndSettle();
    expect(find.byType(SettingsContentScreen), findsOneWidget);
    expect(find.byType(SettingsAppearanceScreen), findsNothing);
    // Nothing was pushed: still the settings route.
    final router = GoRouter.of(tester.element(find.text('Settings')));
    expect(router.state.uri.path, '/more/settings');
    await _settle(tester);
  });

  testWidgets('wide: a deep link opens its category beside the list', (
    tester,
  ) async {
    await _pump(
      tester,
      const Size(1280, 800),
      initial: '/more/settings/content',
    );
    expect(find.byType(SettingsContentScreen), findsOneWidget);
    expect(find.text('Settings'), findsOneWidget);
    await _settle(tester);
  });

  testWidgets('narrow: the list, and a tap opens the page on its own', (
    tester,
  ) async {
    await _pump(tester, const Size(400, 800));
    expect(find.byType(SettingsAppearanceScreen), findsNothing);
    await tester.tap(find.text('Content'));
    await tester.pumpAndSettle();
    expect(find.byType(SettingsContentScreen), findsOneWidget);
    expect(find.byType(BackButton), findsOneWidget);
    await _settle(tester);
  });

  testWidgets('a page picked beside the list survives the window narrowing', (
    tester,
  ) async {
    await _pump(tester, const Size(1280, 800));
    await tester.tap(find.text('Content'));
    await tester.pumpAndSettle();
    tester.view.physicalSize = const Size(400, 800);
    await tester.pumpAndSettle();
    expect(find.byType(SettingsContentScreen), findsOneWidget);
    // Back returns to the list rather than leaving Settings.
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.byType(SettingsContentScreen), findsNothing);
    expect(find.text('Settings'), findsOneWidget);
    await _settle(tester);
  });

  testWidgets('narrow pick, then wide: one Settings, one Back leaves', (
    tester,
  ) async {
    // A pushed route per pick stacked a second two-pane Settings under
    // the first once the window turned wide.
    await _pump(tester, const Size(800, 1280));
    await tester.tap(find.text('Downloads'));
    await tester.pumpAndSettle();
    final router = GoRouter.of(tester.element(find.byType(SettingsScreen)));
    expect(router.state.uri.path, '/more/settings', reason: 'nothing pushed');

    tester.view.physicalSize = const Size(1280, 800);
    await tester.pumpAndSettle();
    expect(find.byType(SettingsScreen), findsOneWidget);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.byType(SettingsScreen), findsNothing);
    expect(find.text('home'), findsOneWidget);
    await _settle(tester);
  });
}
