// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// More tab.
//
// The page is mostly navigation, which tests poorly and breaks loudly.
// What IS worth pinning is the part that carries state: the two global
// modes are live toggles here as well as in Settings, so the risk is
// them drifting out of sync — showing stale state, or writing to a
// different setting than the Settings screen does.

import 'package:drift/native.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:novel/core/database/database.dart';
import 'package:novel/core/database/database_provider.dart';
import 'package:novel/core/settings/app_settings_service.dart';
import 'package:novel/features/more/ui/more_screen.dart';
import 'package:novel/l10n/app_localizations_delegates.dart';
import 'package:novel/l10n/generated/app_localizations.dart';

void main() {
  late AppDatabase db;

  setUp(() => db = AppDatabase.forTesting(NativeDatabase.memory()));
  tearDown(() => db.close());

  Widget wrap() => ProviderScope(
    overrides: [databaseProvider.overrideWithValue(db)],
    child: MaterialApp(
      localizationsDelegates: kAppLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: const MoreScreen(),
    ),
  );

  Finder switchFor(String label) => find.descendant(
    of: find.ancestor(
      of: find.text(label),
      matching: find.byWidgetPredicate(
        (w) => w.runtimeType.toString() == 'AppListRow',
      ),
    ),
    matching: find.byType(Switch),
  );

  Future<void> settle(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
  }

  testWidgets('every destination is reachable and grouped', (tester) async {
    await tester.pumpWidget(wrap());
    await tester.pumpAndSettle();

    for (final label in [
      'Upcoming',
      'Statistics',
      'Downloads',
      'Settings',
      'About',
    ]) {
      expect(find.text(label), findsOneWidget, reason: label);
    }
    // AppSectionHeader upper-cases its label — the all-caps section
    // caption is part of the project's type system, so
    // assert what actually renders rather than the source string.
    expect(find.text('YOUR READING'), findsOneWidget);
    expect(find.text('APP'), findsOneWidget);

    await settle(tester);
  });

  testWidgets('the quick toggles default off and reflect stored state', (
    tester,
  ) async {
    await tester.pumpWidget(wrap());
    await tester.pumpAndSettle();

    expect(tester.widget<Switch>(switchFor('Downloaded only')).value, isFalse);
    expect(tester.widget<Switch>(switchFor('Incognito mode')).value, isFalse);

    await settle(tester);
  });

  testWidgets('toggling here writes the SAME setting Settings does', (
    tester,
  ) async {
    // The whole risk of duplicating a control on two screens: it starts
    // writing somewhere else and the two disagree.
    await tester.pumpWidget(wrap());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Downloaded only'));
    await tester.pumpAndSettle();
    expect(await AppSettingsService(db).getDownloadedOnlyMode(), isTrue);
    expect(await AppSettingsService(db).getIncognitoMode(), isFalse);

    await tester.tap(find.text('Incognito mode'));
    await tester.pumpAndSettle();
    expect(await AppSettingsService(db).getIncognitoMode(), isTrue);

    await settle(tester);
  });

  testWidgets('a mode set elsewhere shows as on when the page opens', (
    tester,
  ) async {
    await AppSettingsService(db).setIncognitoMode(true);

    await tester.pumpWidget(wrap());
    await tester.pumpAndSettle();

    expect(tester.widget<Switch>(switchFor('Incognito mode')).value, isTrue);
    expect(tester.widget<Switch>(switchFor('Downloaded only')).value, isFalse);

    await settle(tester);
  });
}
