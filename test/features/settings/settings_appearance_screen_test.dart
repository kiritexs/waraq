// Widget test for Settings → Appearance — Phase 5c.
//
// Asserts the picker renders each option, defaults to System, and
// tapping a different tile persists via AppSettingsService (the same
// row read by `appThemeModeProvider` on the next emission).

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:novel/core/database/database.dart';
import 'package:novel/core/database/database_provider.dart';
import 'package:novel/core/settings/app_settings_service.dart';
import 'package:novel/features/settings/ui/settings_appearance_screen.dart';
import 'package:novel/l10n/generated/app_localizations.dart';

Widget _wrap(AppDatabase db) {
  return ProviderScope(
    overrides: [databaseProvider.overrideWithValue(db)],
    child: MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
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

void main() {
  testWidgets('renders all four theme-mode tiles and defaults to System', (
    tester,
  ) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);

    await tester.pumpWidget(_wrap(db));
    await tester.pumpAndSettle();

    // "System default" appears twice (theme + locale sections);
    // labelled theme tiles each appear once.
    expect(find.text('System default'), findsNWidgets(2));
    expect(find.text('Light'), findsOneWidget);
    expect(find.text('Dark'), findsOneWidget);
    expect(find.text('AMOLED Black'), findsOneWidget);

    // The System tile is the one whose RadioListTile is selected.
    final systemTile = find
        .byType(RadioListTile<AppThemeMode>)
        .evaluate()
        .map((e) => e.widget as RadioListTile<AppThemeMode>)
        .firstWhere((t) => t.value == AppThemeMode.system);
    expect(systemTile.groupValue, AppThemeMode.system);

    await _settle(tester);
  });

  testWidgets('renders locale picker section and defaults to System', (
    tester,
  ) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);

    await tester.pumpWidget(_wrap(db));
    await tester.pumpAndSettle();

    expect(find.text('Theme'), findsOneWidget);
    expect(find.text('Language'), findsOneWidget);
    expect(find.text('English'), findsOneWidget);
    expect(find.text('العربية'), findsOneWidget);

    final localeTiles = find
        .byType(RadioListTile<Locale?>)
        .evaluate()
        .map((e) => e.widget as RadioListTile<Locale?>)
        .toList();
    expect(localeTiles.length, 3);
    final systemLocale = localeTiles.firstWhere((t) => t.value == null);
    expect(systemLocale.groupValue, isNull);

    await _settle(tester);
  });

  testWidgets('tapping Arabic locale persists and the picker reflects it', (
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

    final arabicTile = find
        .byType(RadioListTile<Locale?>)
        .evaluate()
        .map((e) => e.widget as RadioListTile<Locale?>)
        .firstWhere((t) => t.value == const Locale('ar'));
    expect(arabicTile.groupValue, const Locale('ar'));

    await _settle(tester);
  });

  testWidgets(
    'tapping AMOLED writes the corresponding row and the stream re-emits',
    (tester) async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);

      await tester.pumpWidget(_wrap(db));
      await tester.pumpAndSettle();

      await tester.tap(find.text('AMOLED Black'));
      await tester.pumpAndSettle();

      // DB row was written via the service.
      final svc = AppSettingsService(db);
      expect(await svc.getThemeMode(), AppThemeMode.amoled);

      // And the picker reflects the new selection (the AMOLED radio
      // tile is now the one whose value matches its groupValue).
      final amoledTile = find
          .byType(RadioListTile<AppThemeMode>)
          .evaluate()
          .map((e) => e.widget as RadioListTile<AppThemeMode>)
          .firstWhere((t) => t.value == AppThemeMode.amoled);
      expect(amoledTile.groupValue, AppThemeMode.amoled);

      await _settle(tester);
    },
  );
}
