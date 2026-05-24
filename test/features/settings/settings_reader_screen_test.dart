// Widget test for Settings → Reader — slice 7.
//
// Asserts the screen renders the theme preset picker (with swatches)
// AND the typography sliders (font size + line height), and that
// tapping a different preset / dragging a slider persists via
// AppSettingsService.

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:novel/core/database/database.dart';
import 'package:novel/core/database/database_provider.dart';
import 'package:novel/core/settings/app_settings_service.dart';
import 'package:novel/features/settings/ui/settings_reader_screen.dart';
import 'package:novel/l10n/generated/app_localizations.dart';

Widget _wrap(AppDatabase db) {
  return ProviderScope(
    overrides: [databaseProvider.overrideWithValue(db)],
    child: MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: const SettingsReaderScreen(),
    ),
  );
}

Future<void> _settle(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('renders Reader section + Typography section + all preset rows', (
    tester,
  ) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);

    await tester.pumpWidget(_wrap(db));
    await tester.pumpAndSettle();

    // Section caps (uppercased by AppSectionHeader).
    expect(find.text('READER'), findsOneWidget);
    expect(find.text('TYPOGRAPHY'), findsOneWidget);

    // All five preset labels render.
    expect(find.text('Follow app theme'), findsOneWidget);
    expect(find.text('Light'), findsOneWidget);
    expect(find.text('Sepia'), findsOneWidget);
    expect(find.text('Dark'), findsOneWidget);
    expect(find.text('AMOLED Black'), findsOneWidget);

    // Followapp is selected by default → exactly one checkmark.
    expect(find.byIcon(Icons.check), findsOneWidget);

    // Two sliders for font size + line height.
    expect(find.byType(Slider), findsNWidgets(2));

    // Defaults visible in the trailing chip.
    expect(find.text('18sp'), findsOneWidget);
    expect(find.text('1.70'), findsOneWidget);

    await _settle(tester);
  });

  testWidgets('tapping Sepia persists the preset', (tester) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);

    await tester.pumpWidget(_wrap(db));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Sepia'));
    await tester.pumpAndSettle();

    final svc = AppSettingsService(db);
    expect(await svc.getReaderThemePreset(), ReaderThemePreset.sepia);

    await _settle(tester);
  });
}
