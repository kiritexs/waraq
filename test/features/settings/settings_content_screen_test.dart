// Widget test for Settings → Content — Phase 5c.
//
// Asserts the NSFW toggle reads from `showNsfwSourcesProvider`, defaults
// to off (per ARCHITECTURE.md §15.3), and flips the persisted setting
// when the user taps it. Repainted 2026-05-18 — the screen now uses
// a bare `Switch` inside the trailing slot of an `AppListRow`
// (custom widget) instead of `SwitchListTile`.

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:novel/core/database/database.dart';
import 'package:novel/core/database/database_provider.dart';
import 'package:novel/core/settings/app_settings_service.dart';
import 'package:novel/features/settings/ui/settings_content_screen.dart';
import 'package:novel/l10n/generated/app_localizations.dart';

Widget _wrap(AppDatabase db) {
  return ProviderScope(
    overrides: [databaseProvider.overrideWithValue(db)],
    child: MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: const SettingsContentScreen(),
    ),
  );
}

Future<void> _settle(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('toggle defaults to off (NSFW hidden) on a fresh DB', (
    tester,
  ) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);

    await tester.pumpWidget(_wrap(db));
    await tester.pumpAndSettle();

    final sw = tester.widget<Switch>(find.byType(Switch));
    expect(sw.value, isFalse);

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

    final sw = tester.widget<Switch>(find.byType(Switch));
    expect(sw.value, isTrue);

    await _settle(tester);
  });
}
