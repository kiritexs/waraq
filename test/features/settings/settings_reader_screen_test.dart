// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Widget test for Settings → Reader — slice 7.
//
// Asserts the screen renders the theme preset picker (with swatches)
// AND the typography sliders (font size + line height), and that
// tapping a different preset / dragging a slider persists via
// AppSettingsService.

import 'package:drift/native.dart';
import 'package:flutter/foundation.dart'
    show debugDefaultTargetPlatformOverride;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:novel/core/database/database.dart';
import 'package:novel/core/database/database_provider.dart';
import 'package:novel/core/settings/app_settings_service.dart';
import 'package:novel/features/settings/ui/settings_reader_screen.dart';
import 'package:novel/l10n/app_localizations_delegates.dart';
import 'package:novel/l10n/generated/app_localizations.dart';

Widget _wrap(AppDatabase db) {
  return ProviderScope(
    overrides: [databaseProvider.overrideWithValue(db)],
    child: MaterialApp(
      localizationsDelegates: kAppLocalizationsDelegates,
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
  _storedValuesReachTheScreen();
  _textWidth();
  testWidgets('renders Theme section + Typography section + all preset rows', (
    tester,
  ) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);

    await tester.pumpWidget(_wrap(db));
    await tester.pumpAndSettle();

    // Section caps (uppercased by AppSectionHeader).
    expect(find.text('THEME'), findsOneWidget);
    expect(find.text('TYPOGRAPHY'), findsOneWidget);

    // All five preset labels render.
    expect(find.text('Follow app theme'), findsOneWidget);
    expect(find.text('Light'), findsOneWidget);
    expect(find.text('Sepia'), findsOneWidget);
    expect(find.text('Dark'), findsOneWidget);
    expect(find.text('AMOLED Black'), findsOneWidget);

    // Followapp is selected by default → exactly one checkmark.
    expect(find.byIcon(Icons.check), findsOneWidget);

    // Three sliders: font size, line height, paragraph spacing.
    //
    // This asserted TWO for as long as this screen re-implemented a
    // subset of the reader's controls by hand. It now renders the same
    // `ReaderSettingsControls` the in-reader sheet does, so paragraph
    // spacing — and text align, margin, full screen, keep screen on,
    // progress, images — are here too. A user who used a knob mid-read
    // can now find it in Settings.
    expect(find.byType(Slider), findsNWidgets(3));

    // Defaults visible in the trailing chip.
    expect(find.text('18sp'), findsOneWidget);
    expect(find.text('1.70'), findsOneWidget);

    // The controls that used to exist ONLY in the sheet. They sit below
    // the fold, and a ListView does not build what it cannot show — so
    // scroll to them, which asserts they exist as a side effect.
    for (final label in const ['Full screen', 'Keep screen on']) {
      await tester.dragUntilVisible(
        find.text(label),
        find.byType(Scrollable).first,
        const Offset(0, -220),
      );
      expect(find.text(label), findsOneWidget);
    }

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

// ── Text width: only where it can matter ─────────────────────────────
//
// On a phone-narrow window no width option changes anything, so the row
// is not offered there; on a desktop window it is, and the choice sticks.
void _textWidth() {
  void sizeWindow(WidgetTester tester, Size size) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
  }

  Future<void> scrollTo(WidgetTester tester, String label) =>
      tester.dragUntilVisible(
        find.text(label),
        find.byType(Scrollable).first,
        const Offset(0, -220),
      );

  testWidgets('a desktop window offers Text width, and Full persists', (
    tester,
  ) async {
    sizeWindow(tester, const Size(1280, 900));
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);

    await tester.pumpWidget(_wrap(db));
    await tester.pumpAndSettle();
    await scrollTo(tester, 'Text width');
    // The label can be on screen with its segments still below the fold.
    await tester.ensureVisible(find.text('Full'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Full'));
    await tester.pumpAndSettle();

    expect(
      await AppSettingsService(db).getReaderTextWidth(),
      ReaderTextWidth.full,
    );
    await _settle(tester);
  });

  testWidgets('a phone does not show a control that would do nothing', (
    tester,
  ) async {
    sizeWindow(tester, const Size(400, 900));
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);

    await tester.pumpWidget(_wrap(db));
    await tester.pumpAndSettle();
    // Margin sits just above where Text width would be.
    await scrollTo(tester, 'Margin');

    expect(find.text('Text width'), findsNothing);
    await _settle(tester);
  });

  testWidgets('four width options fit the 400 px desktop side panel', (
    tester,
  ) async {
    // The in-reader sheet becomes a 400 px side panel on a wide window —
    // the tightest place these four labelled segments render.
    sizeWindow(tester, const Size(1280, 900));
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: MaterialApp(
          localizationsDelegates: kAppLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(
            body: Align(
              alignment: Alignment.centerRight,
              child: SizedBox(width: 400, child: SettingsReaderScreen()),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await scrollTo(tester, 'Text width');

    expect(find.text('Full'), findsOneWidget);
    expect(tester.takeException(), isNull, reason: 'the segments overflowed');
    await _settle(tester);
  });
}

// ── Stored values must actually reach the screen ─────────────────────
//
// The screen renders the SAME `ReaderSettingsControls` as the in-reader
// sheet, which is a CONTROLLED widget: it mirrors the bundle into
// `late` fields so a slider can move smoothly without a round-trip to
// the database.
//
// `late` initialisers run exactly once. The sheet is fine — the reader
// hands it a snapshot it has already loaded. This screen hands it
// STREAMS, and gates only on the theme preset, falling back to defaults
// for the other eight while their streams are still loading. If the
// mirror latches during that window it keeps the default forever and
// shows the user a value the app is not using.
void _storedValuesReachTheScreen() {
  testWidgets('a stored font size is shown, not the default', (tester) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    await AppSettingsService(db).setReaderFontSize(24);

    await tester.pumpWidget(_wrap(db));
    await tester.pumpAndSettle();

    expect(
      find.text('24sp'),
      findsOneWidget,
      reason:
          'the screen latched the 18sp default while the stream was still '
          'loading — it is showing a font size the reader does not use',
    );
    expect(find.text('18sp'), findsNothing);

    await _settle(tester);
  });

  testWidgets('and a stored toggle is shown, not the default', (tester) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    // Default is ON; store OFF and it must render OFF.
    await AppSettingsService(db).setReaderImmersive(false);

    await tester.pumpWidget(_wrap(db));
    await tester.pumpAndSettle();

    await tester.dragUntilVisible(
      find.text('Full screen'),
      find.byType(Scrollable).first,
      const Offset(0, -220),
    );
    final sw = tester.widget<Switch>(
      find.descendant(
        of: find
            .ancestor(of: find.text('Full screen'), matching: find.byType(Row))
            .first,
        matching: find.byType(Switch),
      ),
    );
    expect(
      sw.value,
      isFalse,
      reason: 'the toggle latched its default instead of the stored value',
    );

    await _settle(tester);
  });

  testWidgets('Hide harakat is offered and persists', (tester) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);

    await tester.pumpWidget(_wrap(db));
    await tester.pumpAndSettle();
    await tester.dragUntilVisible(
      find.text('Hide harakat'),
      find.byType(Scrollable).first,
      const Offset(0, -220),
    );
    final toggle = find.descendant(
      of: find
          .ancestor(of: find.text('Hide harakat'), matching: find.byType(Row))
          .first,
      matching: find.byType(Switch),
    );
    // The switch can still sit below the fold when its label is in view.
    await tester.ensureVisible(toggle);
    await tester.pumpAndSettle();
    await tester.tap(toggle);
    await tester.pumpAndSettle();

    expect(await AppSettingsService(db).getReaderHideHarakat(), isTrue);
    await _settle(tester);
  });

  testWidgets('Full screen is only offered where it works (Android)', (
    tester,
  ) async {
    // It hides Android's system bars; on desktop the switch moved and
    // nothing happened. Desktop full screen is F11 in the reader.
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);

    await tester.pumpWidget(_wrap(db));
    await tester.pumpAndSettle();
    await tester.dragUntilVisible(
      find.text('Hide harakat'),
      find.byType(Scrollable).first,
      const Offset(0, -220),
    );

    expect(find.text('Full screen'), findsNothing);
    await _settle(tester);
    debugDefaultTargetPlatformOverride = null;
  });
}
