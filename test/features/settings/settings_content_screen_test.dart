// Widget test for Settings → Content — Phase 5c.
//
// Asserts the NSFW toggle reads from `showNsfwSourcesProvider`, defaults
// to off (per ARCHITECTURE.md §15.3), and flips the persisted setting
// when the user taps it.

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

    final tile = tester.widget<SwitchListTile>(find.byType(SwitchListTile));
    expect(tile.value, isFalse);

    await _settle(tester);
  });

  testWidgets('tapping the switch persists true and the tile reflects it', (
    tester,
  ) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);

    await tester.pumpWidget(_wrap(db));
    await tester.pumpAndSettle();

    // Tap the switch — the tile renders the label, tapping anywhere
    // on the SwitchListTile toggles it.
    await tester.tap(find.byType(SwitchListTile));
    await tester.pumpAndSettle();

    final svc = AppSettingsService(db);
    expect(await svc.getShowNsfwSources(), isTrue);

    final tile = tester.widget<SwitchListTile>(find.byType(SwitchListTile));
    expect(tile.value, isTrue);

    await _settle(tester);
  });
}
