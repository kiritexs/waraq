// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:novel/core/theme/app_theme.dart';
import 'package:novel/l10n/app_localizations_delegates.dart';
import 'package:novel/l10n/generated/app_localizations.dart';
import 'package:novel/widgets/app_toast.dart';

void main() {
  final messengerKey = GlobalKey<ScaffoldMessengerState>();
  ScaffoldMessengerState messenger() => messengerKey.currentState!;

  Future<void> pumpApp(WidgetTester tester) => tester.pumpWidget(
    MaterialApp(
      scaffoldMessengerKey: messengerKey,
      theme: buildLightTheme(),
      localizationsDelegates: kAppLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: const Scaffold(body: SizedBox.expand()),
    ),
  );

  /// Lets the host snackbar and the cards animate in.
  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
  }

  /// Ends a test with no toast timers left running.
  Future<void> finish(WidgetTester tester) async {
    messenger().clearToasts();
    await tester.pumpAndSettle();
  }

  Material cardOf(WidgetTester tester, String message) => tester.widget(
    find
        .ancestor(of: find.text(message), matching: find.byType(Material))
        .first,
  );

  testWidgets('an error is an error card; a notice is on the inverse surface', (
    tester,
  ) async {
    await pumpApp(tester);
    final scheme = buildLightTheme().colorScheme;
    messenger().showErrorToast('Couldn’t refresh Rewayat Club.');
    messenger().showInfoToast('Plugin installed');
    await settle(tester);
    expect(
      cardOf(tester, 'Couldn’t refresh Rewayat Club.').color,
      scheme.errorContainer,
    );
    expect(cardOf(tester, 'Plugin installed').color, scheme.inverseSurface);
    expect(find.byIcon(Icons.error_outline), findsOneWidget);
    await finish(tester);
  });

  testWidgets('they stack, newest at the bottom, three at most', (
    tester,
  ) async {
    await pumpApp(tester);
    for (final m in ['one', 'two', 'three', 'four']) {
      messenger().showInfoToast(m);
    }
    await settle(tester);
    expect(find.text('one'), findsNothing, reason: 'the oldest left');
    final ys = [
      for (final m in ['two', 'three', 'four'])
        tester.getCenter(find.text(m)).dy,
    ];
    expect(ys, orderedEquals([...ys]..sort()));
    await finish(tester);
  });

  testWidgets('the same error twice is one card', (tester) async {
    await pumpApp(tester);
    messenger().showErrorToast('Couldn’t refresh');
    await settle(tester);
    messenger().showErrorToast('Couldn’t refresh');
    await settle(tester);
    expect(find.text('Couldn’t refresh'), findsOneWidget);
    await finish(tester);
  });

  testWidgets('each leaves on its own timer; the host goes with the last', (
    tester,
  ) async {
    await pumpApp(tester);
    messenger().showInfoToast('saved');
    messenger().showErrorToast('failed');
    await settle(tester);
    await tester.pump(const Duration(seconds: 4));
    await settle(tester);
    expect(find.text('saved'), findsNothing, reason: 'a notice: 4 s');
    expect(find.text('failed'), findsOneWidget, reason: 'an error: 6 s');
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(find.text('failed'), findsNothing);
    expect(find.byType(SnackBar), findsNothing);
    await finish(tester);
  });

  testWidgets('Undo runs once and takes its card away', (tester) async {
    await pumpApp(tester);
    var undone = 0;
    messenger().showUndoToast(
      'Repository removed',
      undoLabel: 'Undo',
      onUndo: () => undone++,
    );
    await settle(tester);
    await tester.tap(find.text('Undo'));
    await settle(tester);
    expect(undone, 1);
    expect(find.text('Repository removed'), findsNothing);
    await finish(tester);
  });

  testWidgets('a sideways swipe dismisses one card, not the others', (
    tester,
  ) async {
    await pumpApp(tester);
    messenger().showInfoToast('keep me');
    messenger().showInfoToast('swipe me');
    await settle(tester);
    await tester.drag(find.text('swipe me'), const Offset(500, 0));
    await tester.pumpAndSettle();
    expect(find.text('swipe me'), findsNothing);
    expect(find.text('keep me'), findsOneWidget);
    await finish(tester);
  });

  testWidgets('clearToasts empties the stack and closes the host', (
    tester,
  ) async {
    await pumpApp(tester);
    messenger().showInfoToast('a');
    messenger().showErrorToast('b');
    await settle(tester);
    messenger().clearToasts();
    await tester.pumpAndSettle();
    expect(find.text('a'), findsNothing);
    expect(find.byType(SnackBar), findsNothing);
    // And it starts again cleanly.
    messenger().showInfoToast('c');
    await settle(tester);
    expect(find.text('c'), findsOneWidget);
    await finish(tester);
  });

  Rect cardRect(WidgetTester tester, String message) => tester.getRect(
    find
        .ancestor(of: find.text(message), matching: find.byType(Material))
        .first,
  );

  testWidgets('phone: cards span the width less the gutters', (tester) async {
    tester.view.physicalSize = const Size(393, 873);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpApp(tester);
    messenger().showErrorToast('Couldn’t refresh Rewayat Club.');
    await settle(tester);
    final card = cardRect(tester, 'Couldn’t refresh Rewayat Club.');
    expect(card.width, closeTo(393.0 - 24, 0.5));
    expect(card.center.dx, closeTo(393 / 2, 1));
    expect(card.bottom, lessThanOrEqualTo(873));
    await finish(tester);
  });

  // Centred on a wide window, a toast sat across the divider of a two-pane
  // screen — half over Settings' list, half over its page.
  for (final (name, size) in [
    ('tablet', const Size(820, 1180)),
    ('desktop', const Size(1280, 800)),
  ]) {
    testWidgets('$name: cards sit at the bottom end corner', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await pumpApp(tester);
      messenger().showErrorToast('Couldn’t refresh Rewayat Club.');
      await settle(tester);
      final card = cardRect(tester, 'Couldn’t refresh Rewayat Club.');
      expect(card.width, closeTo(kToastMaxWidth, 0.5));
      expect(card.right, closeTo(size.width - 12, 1));
      expect(card.bottom, lessThanOrEqualTo(size.height));
      await finish(tester);
    });
  }

  // The phone report: on a desktop the shell's content Scaffold stands
  // beside the navigation rail, and margins worked out from the WINDOW
  // squeezed the cards to a sliver.
  testWidgets('desktop beside a rail: full-width cards in the content', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        scaffoldMessengerKey: messengerKey,
        theme: buildLightTheme(),
        localizationsDelegates: kAppLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const Row(
          children: [
            SizedBox(width: 256), // the navigation rail
            Expanded(child: Scaffold(body: SizedBox.expand())),
          ],
        ),
      ),
    );
    messenger().showInfoToast('Nothing to clean up.');
    await settle(tester);
    final card = cardRect(tester, 'Nothing to clean up.');
    expect(card.width, closeTo(kToastMaxWidth, 0.5));
    expect(card.right, closeTo(1280 - 12, 1));
    expect(card.left, greaterThan(256));
    await finish(tester);
  });

  testWidgets('desktop, Arabic: the end corner is the left one', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        scaffoldMessengerKey: messengerKey,
        locale: const Locale('ar'),
        theme: buildLightTheme(),
        localizationsDelegates: kAppLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const Scaffold(body: SizedBox.expand()),
      ),
    );
    messenger().showErrorToast('failed');
    await settle(tester);
    final card = cardRect(tester, 'failed');
    expect(card.left, closeTo(12, 1));
    expect(card.width, closeTo(kToastMaxWidth, 0.5));
    await finish(tester);
  });

  testWidgets('desktop: clicks beside the cards reach the screen', (
    tester,
  ) async {
    // A full-width transparent host would swallow them.
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    var taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        scaffoldMessengerKey: messengerKey,
        theme: buildLightTheme(),
        localizationsDelegates: kAppLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => taps++,
            child: const SizedBox.expand(),
          ),
        ),
      ),
    );
    messenger().showInfoToast('Saved');
    await settle(tester);
    final card = tester.getRect(
      find
          .ancestor(of: find.text('Saved'), matching: find.byType(Material))
          .first,
    );
    // Beside the card, at the same height.
    await tester.tapAt(Offset(40, card.center.dy));
    expect(taps, 1);
    await finish(tester);
  });

  testWidgets('two Undos with the same words are two toasts', (tester) async {
    // Remove repository A, then B: each Undo puts back its own.
    await pumpApp(tester);
    final undone = <String>[];
    messenger().showUndoToast(
      'Repository removed',
      undoLabel: 'Undo',
      onUndo: () => undone.add('A'),
    );
    messenger().showUndoToast(
      'Repository removed',
      undoLabel: 'Undo',
      onUndo: () => undone.add('B'),
    );
    await settle(tester);
    expect(find.text('Repository removed'), findsNWidgets(2));
    await tester.tap(find.text('Undo').first);
    await settle(tester);
    expect(undone, ['A']);
    await finish(tester);
  });

  testWidgets('a screen-reader user keeps an Undo until they dismiss it', (
    tester,
  ) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(accessibleNavigation: true);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await pumpApp(tester);
    messenger().showUndoToast(
      'History cleared',
      undoLabel: 'Undo',
      onUndo: () {},
    );
    await settle(tester);
    await tester.pump(const Duration(minutes: 1));
    expect(find.text('History cleared'), findsOneWidget);
    await finish(tester);
  });

  testWidgets('a toast arriving while the old bar leaves shows once', (
    tester,
  ) async {
    await pumpApp(tester);
    messenger().showInfoToast('first');
    await settle(tester);
    await tester.pump(const Duration(seconds: 4)); // first's time is up
    await tester.pump(const Duration(milliseconds: 60)); // bar leaving
    messenger().showInfoToast('second');
    await tester.pump();
    // Not drawn in the leaving bar; it waits for its own.
    expect(find.text('second'), findsNothing);
    await tester.pumpAndSettle();
    expect(find.text('second'), findsOneWidget);
    await finish(tester);
  });

  // The phone report: a source's error showed on its page, then again on
  // Browse after closing the page. The messenger draws its host bar on
  // every page's Scaffold — the covered one too, with its animations
  // paused — so the copy beneath ran its entrance on the way back.
  group('a toast that follows the user to another page', () {
    final navKey = GlobalKey<NavigatorState>();

    Future<void> pumpTwoPages(WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: navKey,
          scaffoldMessengerKey: messengerKey,
          theme: buildLightTheme(),
          localizationsDelegates: kAppLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(body: Text('browse')),
        ),
      );
      navKey.currentState!.push(
        MaterialPageRoute<void>(
          builder: (_) => const Scaffold(body: Text('source page')),
        ),
      );
      await tester.pumpAndSettle();
    }

    /// Every copy's opacity, the covered page's included.
    List<double> opacitiesOf(WidgetTester tester, String message) => [
      for (final text in find.text(message, skipOffstage: false).evaluate())
        tester
            .widget<Opacity>(
              find
                  .ancestor(
                    of: find.byElementPredicate(
                      (e) => e == text,
                      skipOffstage: false,
                    ),
                    matching: find.byType(Opacity, skipOffstage: false),
                  )
                  .first,
            )
            .opacity,
    ];

    testWidgets('does not enter again when the user goes back', (tester) async {
      await pumpTwoPages(tester);
      messenger().showErrorToast('source failed');
      await settle(tester);
      await tester.pump(const Duration(seconds: 2));

      navKey.currentState!.pop();
      // The page beneath comes back on the first frames of the pop — the
      // moment its copy used to start fading in.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      expect(opacitiesOf(tester, 'source failed'), everyElement(1.0));
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
      expect(find.text('browse'), findsOneWidget);
      expect(find.text('source failed'), findsOneWidget);
      await finish(tester);
    });

    testWidgets('leaves on its first clock, not a new one', (tester) async {
      await pumpTwoPages(tester);
      messenger().showErrorToast('source failed');
      await settle(tester);
      await tester.pump(const Duration(seconds: 3));
      navKey.currentState!.pop();
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
      // An error lives 6 s from when it first showed.
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      expect(find.text('source failed'), findsNothing);
      await finish(tester);
    });

    testWidgets('a page opened later shows it in place', (tester) async {
      await pumpApp(tester);
      messenger().showErrorToast('failed');
      await settle(tester);
      await tester.pump(const Duration(seconds: 1));
      final nav = tester.state<NavigatorState>(find.byType(Navigator));
      nav.push(
        MaterialPageRoute<void>(
          builder: (_) => const Scaffold(body: Text('next page')),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      final copies = opacitiesOf(tester, 'failed');
      expect(copies, hasLength(2), reason: 'both pages draw the bar');
      expect(copies, everyElement(1.0));
      await finish(tester);
    });
  });

  testWidgets('screen-reader users get double the time', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(accessibleNavigation: true);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await pumpApp(tester);
    messenger().showInfoToast('saved');
    await settle(tester);
    await tester.pump(const Duration(seconds: 5));
    expect(find.text('saved'), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    expect(find.text('saved'), findsNothing);
    await finish(tester);
  });
}
