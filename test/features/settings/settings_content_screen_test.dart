// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Widget test for Settings → Content — Phase 5c.
//
// Asserts the NSFW toggle reads from `showNsfwSourcesProvider`, defaults
// to off, and flips the persisted setting
// when the user taps it. Repainted 2026-05-18 — the screen now uses
// a bare `Switch` inside the trailing slot of an `AppListRow`
// (custom widget) instead of `SwitchListTile`.
//
// The screen now hosts THREE switches (incognito, downloaded-only,
// NSFW), so every lookup below is scoped to its own row rather than
// `find.byType(Switch)` — an unscoped finder would silently start
// asserting against whichever switch happens to be first.

import 'package:drift/native.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:novel/core/database/database.dart';
import 'package:novel/core/database/database_provider.dart';
import 'package:novel/core/settings/app_settings_service.dart';
import 'package:novel/features/settings/ui/settings_content_screen.dart';
import 'package:novel/l10n/app_localizations_delegates.dart';
import 'package:novel/l10n/generated/app_localizations.dart';

Widget _wrap(AppDatabase db) {
  return ProviderScope(
    overrides: [databaseProvider.overrideWithValue(db)],
    child: MaterialApp(
      localizationsDelegates: kAppLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: const SettingsContentScreen(),
    ),
  );
}

Future<void> _settle(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pumpAndSettle();
}

/// The Switch inside the row whose title is [label]. Scoped on purpose:
/// this screen has several, and a bare `find.byType(Switch)` would
/// break (or worse, quietly test the wrong one) every time a row is
/// added.
Finder _switchFor(String label) => find.descendant(
  of: find.ancestor(
    of: find.text(label),
    matching: find.byWidgetPredicate(
      (w) => w.runtimeType.toString() == 'AppListRow',
    ),
  ),
  matching: find.byType(Switch),
);

void main() {
  testWidgets('toggle defaults to off (NSFW hidden) on a fresh DB', (
    tester,
  ) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);

    await tester.pumpWidget(_wrap(db));
    await tester.pumpAndSettle();

    expect(
      tester.widget<Switch>(_switchFor('Show NSFW sources')).value,
      isFalse,
    );

    await _settle(tester);
  });

  testWidgets('tapping the row persists true and the switch reflects it', (
    tester,
  ) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);

    await tester.pumpWidget(_wrap(db));
    await tester.pumpAndSettle();

    // Tap the row label — `onTap` on AppListRow flips the setting.
    // Tapping the Switch directly also works but lands at the same
    // codepath; using the label tap proves the row's onTap wiring.
    await tester.tap(find.text('Show NSFW sources'));
    await tester.pumpAndSettle();

    final svc = AppSettingsService(db);
    expect(await svc.getShowNsfwSources(), isTrue);

    expect(
      tester.widget<Switch>(_switchFor('Show NSFW sources')).value,
      isTrue,
    );

    await _settle(tester);
  });

  testWidgets('incognito and downloaded-only both default to off', (
    tester,
  ) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);

    await tester.pumpWidget(_wrap(db));
    await tester.pumpAndSettle();

    // Both change app-wide behaviour, so an accidental default of ON
    // would be a surprising and hard-to-diagnose state to land in.
    expect(tester.widget<Switch>(_switchFor('Incognito mode')).value, isFalse);
    expect(tester.widget<Switch>(_switchFor('Downloaded only')).value, isFalse);

    await _settle(tester);
  });

  testWidgets('hide-in-library defaults off and persists when tapped', (
    tester,
  ) async {
    // Default OFF matters: the in-library badge already marks these, and
    // hiding them by default would make every source look emptier than
    // it is the first time someone opens it.
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    await tester.pumpWidget(_wrap(db));
    await tester.pumpAndSettle();

    const label = 'Hide novels already in your library';
    expect(tester.widget<Switch>(_switchFor(label)).value, isFalse);

    await tester.tap(find.text(label));
    await tester.pumpAndSettle();

    expect(await AppSettingsService(db).getHideInLibraryResults(), isTrue);
    expect(tester.widget<Switch>(_switchFor(label)).value, isTrue);

    await _settle(tester);
  });

  testWidgets('tapping downloaded-only persists it', (tester) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);

    await tester.pumpWidget(_wrap(db));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Downloaded only'));
    await tester.pumpAndSettle();

    expect(await AppSettingsService(db).getDownloadedOnlyMode(), isTrue);
    expect(tester.widget<Switch>(_switchFor('Downloaded only')).value, isTrue);
    // The other modes must be untouched — these three share a panel but
    // not their state.
    expect(await AppSettingsService(db).getIncognitoMode(), isFalse);
    expect(await AppSettingsService(db).getShowNsfwSources(), isFalse);

    await _settle(tester);
  });
}
