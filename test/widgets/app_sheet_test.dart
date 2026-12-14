// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:novel/core/theme/app_theme.dart';
import 'package:novel/l10n/app_localizations_delegates.dart';
import 'package:novel/l10n/generated/app_localizations.dart';
import 'package:novel/widgets/app_sheet/app_sheets.dart';

void main() {
  /// Pumps a button that opens [open]; the sheet's result lands in [out].
  Future<void> pumpOpener(
    WidgetTester tester,
    Future<Object?> Function(BuildContext) open,
    List<Object?> out, {
    Locale locale = const Locale('en'),
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildLightTheme(),
        locale: locale,
        localizationsDelegates: kAppLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: TextButton(
                onPressed: () async => out.add(await open(context)),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  Future<bool> confirm(BuildContext context) => confirmPermanentAction(
    context: context,
    title: 'Remove 12 downloads?',
    message: '340 MB of saved chapters will be deleted.',
    confirmLabel: 'Remove downloads',
  );

  group('confirmPermanentAction', () {
    testWidgets('the destructive action confirms', (tester) async {
      final out = <Object?>[];
      await pumpOpener(tester, confirm, out);
      expect(find.text('Remove 12 downloads?'), findsOneWidget);
      expect(find.text('340 MB of saved chapters will be deleted.'), findsOne);
      // The action is drawn in the error colour, with its icon.
      final label = tester.widget<Text>(find.text('Remove downloads'));
      expect(label.style?.color, buildLightTheme().colorScheme.error);
      expect(find.byIcon(Icons.delete_outline), findsOneWidget);

      await tester.tap(find.text('Remove downloads'));
      await tester.pumpAndSettle();
      expect(out, [true]);
    });

    testWidgets('Cancel, in its own card, is a no', (tester) async {
      final out = <Object?>[];
      await pumpOpener(tester, confirm, out);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(out, [false]);
    });

    testWidgets('dismissing (scrim tap) is a no, never a yes', (tester) async {
      final out = <Object?>[];
      await pumpOpener(tester, confirm, out);
      await tester.tapAt(const Offset(20, 20));
      await tester.pumpAndSettle();
      expect(out, [false]);
    });

    testWidgets('Arabic at 2x text on a small phone does not overflow', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      final out = <Object?>[];
      await pumpOpener(
        tester,
        (context) => confirmPermanentAction(
          context: context,
          title: 'إزالة 12 تنزيلاً؟',
          message:
              'ستُحذف فصول محفوظة بحجم 340 م.ب من 3 روايات. يمكنك تنزيلها '
              'مجدداً لاحقاً.',
          confirmLabel: 'إزالة التنزيلات',
        ),
        out,
        locale: const Locale('ar'),
      );
      expect(tester.takeException(), isNull);
      expect(find.text('إلغاء'), findsOneWidget);
      await tester.tap(find.text('إزالة التنزيلات'));
      await tester.pumpAndSettle();
      expect(out, [true]);
    });
  });

  group('text input that does work before closing', () {
    testWidgets('a failure shows under the field; the sheet stays open', (
      tester,
    ) async {
      final out = <Object?>[];
      final attempts = <String>[];
      await pumpOpener(
        tester,
        (context) => showAppTextInputSheet(
          context: context,
          title: 'Add repository',
          confirmLabel: 'Add',
          initialValue: 'https://bad.test',
          onSubmit: (url) async {
            attempts.add(url);
            return url.contains('bad') ? 'Couldn’t read that address' : null;
          },
        ),
        out,
      );
      await tester.tap(find.text('Add'));
      await tester.pumpAndSettle();
      expect(find.text('Couldn’t read that address'), findsOneWidget);
      expect(out, isEmpty, reason: 'still open, to fix the URL in place');

      // Editing clears the error; a good URL closes with it.
      await tester.enterText(find.byType(TextField), 'https://good.test');
      await tester.pump();
      expect(find.text('Couldn’t read that address'), findsNothing);
      await tester.tap(find.text('Add'));
      await tester.pumpAndSettle();
      expect(out, ['https://good.test']);
      expect(attempts, ['https://bad.test', 'https://good.test']);
    });

    testWidgets('while it works: progress on the button, no second submit', (
      tester,
    ) async {
      final out = <Object?>[];
      final gate = Completer<String?>();
      var calls = 0;
      await pumpOpener(
        tester,
        (context) => showAppTextInputSheet(
          context: context,
          title: 'Add repository',
          confirmLabel: 'Add',
          initialValue: 'https://slow.test',
          onSubmit: (_) {
            calls++;
            return gate.future;
          },
        ),
        out,
      );
      await tester.tap(find.text('Add'));
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      // Enter while busy is ignored.
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      expect(calls, 1);

      gate.complete(null);
      await tester.pumpAndSettle();
      expect(out, ['https://slow.test']);
    });

    // Closing mid-submit dropped the answer: the work still finished (a
    // repository got added) and nobody heard how it went.
    testWidgets('while it works, Back and a tap outside do not close it', (
      tester,
    ) async {
      final out = <Object?>[];
      final gate = Completer<String?>();
      await pumpOpener(
        tester,
        (context) => showAppTextInputSheet(
          context: context,
          title: 'Add repository',
          confirmLabel: 'Add',
          initialValue: 'https://slow.test',
          onSubmit: (_) => gate.future,
        ),
        out,
      );
      await tester.tap(find.text('Add'));
      await tester.pump();

      await tester.binding.handlePopRoute();
      await tester.pump();
      await tester.tapAt(const Offset(5, 5));
      await tester.pump();
      expect(find.text('Add repository'), findsOneWidget);
      expect(out, isEmpty);

      gate.complete(null);
      await tester.pumpAndSettle();
      expect(out, ['https://slow.test']);
    });
  });

  group('every screen size', () {
    for (final (name, size) in [
      ('phone', Size(393, 873)),
      ('landscape phone', Size(873, 393)),
      ('tablet', Size(820, 1180)),
      ('desktop', Size(1280, 800)),
      ('small desktop window', Size(800, 600)),
    ]) {
      testWidgets('$name: a readable centred column, every part on screen', (
        tester,
      ) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final out = <Object?>[];
        await pumpOpener(tester, confirm, out);
        expect(tester.takeException(), isNull);

        final card = tester.getRect(
          find.ancestor(
            of: find.text('Remove 12 downloads?'),
            matching: find.byType(AppSheetCard),
          ),
        );
        final cancel = tester.getRect(find.byType(AppSheetButtonCard));
        expect(card.width, lessThanOrEqualTo(kAppSheetMaxWidth + 0.01));
        // Centred, and nothing off screen.
        expect(card.center.dx, closeTo(size.width / 2, 1));
        expect(cancel.bottom, lessThanOrEqualTo(size.height));
        expect(card.top, greaterThanOrEqualTo(0));

        await tester.tap(find.text('Remove downloads'));
        await tester.pumpAndSettle();
        expect(out, [true]);
      });
    }

    testWidgets('landscape phone at 2x text: four actions still fit', (
      tester,
    ) async {
      // The download-count sheet: a header and four actions.
      tester.view.physicalSize = const Size(873, 393);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      final out = <Object?>[];
      await pumpOpener(
        tester,
        (context) => showAppActionSheet<int>(
          context: context,
          title: 'Download next',
          actions: [
            for (final n in [5, 10, 25, -1])
              AppSheetAction(value: n, label: 'Next $n chapters'),
          ],
        ),
        out,
      );
      expect(tester.takeException(), isNull);
      // The last action is reachable (scrolled into view if need be).
      await tester.scrollUntilVisible(
        find.text('Next -1 chapters'),
        40,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.tap(find.text('Next -1 chapters'));
      await tester.pumpAndSettle();
      expect(out, [-1]);
    });

    testWidgets('desktop: Escape closes the sheet, and that is a no', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final out = <Object?>[];
      await pumpOpener(tester, confirm, out);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(out, [false]);
    });
  });

  group('pickers', () {
    final choices = [
      for (final c in ['Reading', 'Finished', 'Plan to read'])
        AppSheetChoice(value: c, label: c),
    ];

    testWidgets('one choice: a tap picks and closes; the pick is marked', (
      tester,
    ) async {
      final out = <Object?>[];
      await pumpOpener(
        tester,
        (context) => showAppChoiceSheet<String>(
          context: context,
          title: 'Move to',
          choices: choices,
          selected: 'Finished',
        ),
        out,
      );
      expect(find.byIcon(Icons.radio_button_checked), findsOneWidget);
      await tester.tap(find.text('Plan to read'));
      await tester.pumpAndSettle();
      expect(out, ['Plan to read']);
    });

    testWidgets('many choices scroll inside the card; Cancel stays on screen', (
      tester,
    ) async {
      final out = <Object?>[];
      await pumpOpener(
        tester,
        (context) => showAppChoiceSheet<int>(
          context: context,
          title: 'Pick',
          choices: [
            for (var i = 0; i < 40; i++)
              AppSheetChoice(value: i, label: 'Option $i'),
          ],
        ),
        out,
      );
      expect(tester.takeException(), isNull);
      final cancel = tester.getRect(find.text('Cancel'));
      expect(cancel.bottom, lessThanOrEqualTo(600));
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(out, [null]);
    });

    testWidgets('several choices: toggled, then confirmed as a set', (
      tester,
    ) async {
      final out = <Object?>[];
      await pumpOpener(
        tester,
        (context) => showAppMultiChoiceSheet<String>(
          context: context,
          title: 'Languages',
          choices: choices,
          selected: {'Reading'},
          confirmLabel: 'Apply',
        ),
        out,
      );
      await tester.tap(find.text('Reading'));
      await tester.tap(find.text('Finished'));
      await tester.pump();
      await tester.tap(find.text('Apply'));
      await tester.pumpAndSettle();
      expect(out, [
        {'Finished'},
      ]);
    });

    testWidgets(
      'text input: confirm waits for valid input, returns it trimmed',
      (tester) async {
        final out = <Object?>[];
        await pumpOpener(
          tester,
          (context) => showAppTextInputSheet(
            context: context,
            title: 'New category',
            confirmLabel: 'Create',
          ),
          out,
        );
        await tester.tap(find.text('Create'));
        await tester.pumpAndSettle();
        expect(out, isEmpty, reason: 'empty input cannot be confirmed');

        await tester.enterText(find.byType(TextField), '  Reading  ');
        await tester.pump();
        await tester.tap(find.text('Create'));
        await tester.pumpAndSettle();
        expect(out, ['Reading']);
      },
    );
  });
}
