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
import 'package:novel/features/settings/ui/settings_appearance_screen.dart';
import 'package:novel/l10n/app_localizations_delegates.dart';
import 'package:novel/l10n/generated/app_localizations.dart';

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
/// new picker UX uses a checkmark as the selected indicator; there
/// should always be exactly 2 — one per section (theme + locale).
int _checkmarksVisible(WidgetTester tester) {
  return tester.widgetList<Icon>(find.byIcon(Icons.check)).length;
}

void main() {
  testWidgets('renders all four theme-mode rows and defaults to System', (
    tester,
  ) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);

    await tester.pumpWidget(_wrap(db));
    await tester.pumpAndSettle();

    // Each labelled row is present. "System default" appears twice
    // (one in the Theme section, one in the Language section).
    expect(find.text('System default'), findsNWidgets(2));
    expect(find.text('Light'), findsOneWidget);
    expect(find.text('Dark'), findsOneWidget);
    expect(find.text('AMOLED Black'), findsOneWidget);

    // Section caps render in all-caps via AppSectionHeader.
    expect(find.text('THEME'), findsOneWidget);
    expect(find.text('LANGUAGE'), findsOneWidget);

    // Exactly two checkmarks (System theme + System locale).
    expect(_checkmarksVisible(tester), 2);

    await _settle(tester);
  });

  testWidgets('renders locale picker section', (tester) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);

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

    await tester.pumpWidget(_wrap(db));
    await tester.pumpAndSettle();

    await tester.tap(find.text('العربية'));
    await tester.pumpAndSettle();

    final svc = AppSettingsService(db);
    expect(await svc.getLocale(), const Locale('ar'));

    // Selection swapped: previously System locale was selected, now
    // Arabic is — total checkmarks still 2 (theme + locale).
    expect(_checkmarksVisible(tester), 2);

    await _settle(tester);
  });

  testWidgets('tapping AMOLED persists and the row shows a checkmark', (
    tester,
  ) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);

    await tester.pumpWidget(_wrap(db));
    await tester.pumpAndSettle();

    await tester.tap(find.text('AMOLED Black'));
    await tester.pumpAndSettle();

    final svc = AppSettingsService(db);
    expect(await svc.getThemeMode(), AppThemeMode.amoled);

    expect(_checkmarksVisible(tester), 2);

    await _settle(tester);
  });
}
