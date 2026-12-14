// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Widget test for Settings → Appearance — Phase 5c.
//
// Asserts the picker renders each option, defaults to System, and
// tapping a different tile persists via AppSettingsService. The
// screen was repainted 2026-05-18 — pickers are now custom AppListRows
// with a check icon as the "selected" indicator instead of M3
// RadioListTile circles.

import 'package:drift/native.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:novel/core/database/database.dart';
import 'package:novel/core/database/database_provider.dart';
import 'package:novel/core/settings/app_settings_service.dart';
import 'package:novel/core/theme/app_color_theme.dart';
import 'package:novel/widgets/app_segmented_control.dart';
import 'package:novel/widgets/theme_picker.dart';
import 'package:novel/features/settings/ui/settings_appearance_screen.dart';
import 'package:novel/l10n/app_localizations_delegates.dart';
import 'package:novel/l10n/generated/app_localizations.dart';

/// Tall enough that every section is built: the list is lazy, and the
/// dark styles push Language below a phone-height viewport.
void _tallView(WidgetTester tester) {
  tester.view.physicalSize = const Size(800, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Widget _wrap(AppDatabase db) {
  return ProviderScope(
    overrides: [databaseProvider.overrideWithValue(db)],
    child: MaterialApp(
      localizationsDelegates: kAppLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: const SettingsAppearanceScreen(),
    ),
  );
}

/// Drift's stream-cancellation Timer trips the framework's
/// "Timer is still pending" assert when the test ends — pump an empty
/// tree first so the StreamProvider unsubscribes cleanly.
Future<void> _settle(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pumpAndSettle();
}

/// Counts how many `Icon(Icons.check, …)` widgets are visible. The
/// new picker UX uses a checkmark as the selected indicator — one per
/// picker: locale, the two navigation pickers below it ([_navChecks]),
/// and the chosen theme's preview ([_themeCheck]).
int _checkmarksVisible(WidgetTester tester) {
  return tester.widgetList<Icon>(find.byIcon(Icons.check)).length;
}

/// Navigation style + navigation labels.
const _navChecks = 2;

/// The chosen theme's preview carries its own check.
const _themeCheck = 1;

void main() {
  testWidgets('renders the theme picker; defaults to System and Indigo', (
    tester,
  ) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);

    _tallView(tester);
    await tester.pumpWidget(_wrap(db));
    await tester.pumpAndSettle();

    // Mode is a segmented control; "System default" is the language row.
    expect(find.byType(AppSegmentedControl), findsOneWidget);
    for (final mode in ['System', 'Light', 'Dark']) {
      expect(find.text(mode), findsOneWidget);
    }
    expect(find.text('System default'), findsOneWidget);
    // The colour themes, as previews.
    expect(find.byType(ThemePreviewCard), findsNWidgets(6));
    final indigo = tester.widget<ThemePreviewCard>(
      find.widgetWithText(ThemePreviewCard, 'Indigo'),
    );
    expect(indigo.selected, isTrue);
    // System can be dark, so pure black is offered.
    expect(find.text('Pure black'), findsOneWidget);

    expect(find.text('THEME'), findsOneWidget);
    expect(find.text('LANGUAGE'), findsOneWidget);
    // System locale + the two navigation pickers.
    expect(_checkmarksVisible(tester), 1 + _navChecks + _themeCheck);

    await _settle(tester);
  });

  testWidgets('tapping a mode and a theme persists them', (tester) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);

    _tallView(tester);
    await tester.pumpWidget(_wrap(db));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Dark'));
    await tester.tap(find.text('Teal'));
    await tester.pumpAndSettle();

    final svc = AppSettingsService(db);
    expect(await svc.getThemeMode(), AppThemeMode.dark);
    expect((await svc.getThemeChoice()).theme, AppColorTheme.teal);
    expect(
      tester
          .widget<ThemePreviewCard>(
            find.widgetWithText(ThemePreviewCard, 'Teal'),
          )
          .selected,
      isTrue,
    );

    await _settle(tester);
  });

  testWidgets('renders locale picker section', (tester) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);

    _tallView(tester);
    await tester.pumpWidget(_wrap(db));
    await tester.pumpAndSettle();

    expect(find.text('THEME'), findsOneWidget);
    expect(find.text('LANGUAGE'), findsOneWidget);
    expect(find.text('English'), findsOneWidget);
    expect(find.text('العربية'), findsOneWidget);

    await _settle(tester);
  });

  testWidgets('tapping Arabic locale persists and the row shows a checkmark', (
    tester,
  ) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);

    _tallView(tester);
    await tester.pumpWidget(_wrap(db));
    await tester.pumpAndSettle();

    await tester.tap(find.text('العربية'));
    await tester.pumpAndSettle();

    final svc = AppSettingsService(db);
    expect(await svc.getLocale(), const Locale('ar'));

    // Selection swapped: previously System locale was selected, now
    // Arabic is — still one checkmark per section.
    expect(_checkmarksVisible(tester), 1 + _navChecks + _themeCheck);

    await _settle(tester);
  });

  testWidgets('the pure black switch persists', (tester) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);

    _tallView(tester);
    await tester.pumpWidget(_wrap(db));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Pure black'));
    await tester.pumpAndSettle();

    final svc = AppSettingsService(db);
    expect((await svc.getThemeChoice()).pureBlack, isTrue);
    // The mode is left alone: black is for whenever the app is dark.
    expect(await svc.getThemeMode(), AppThemeMode.system);

    await _settle(tester);
  });

  testWidgets('Light hides pure black', (tester) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);

    _tallView(tester);
    await tester.pumpWidget(_wrap(db));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Light'));
    await tester.pumpAndSettle();

    expect(find.text('Pure black'), findsNothing);
    // The themes stay: they colour Light too.
    expect(find.byType(ThemePreviewCard), findsNWidgets(6));

    await _settle(tester);
  });
}
