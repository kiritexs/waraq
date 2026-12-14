// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// The top-of-app mode banners.
//
// These exist to stop a forgotten mode looking like a bug — "the source
// is broken" when downloaded-only is on, "history stopped working" when
// incognito is. So the properties worth pinning are: they appear when
// the mode is on, they DON'T appear when it isn't (a permanent strip on
// a normal install would be worse than none), and a fast reindex never
// flashes one.

import 'dart:async';

import 'package:drift/native.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:novel/core/database/database.dart';
import 'package:novel/core/database/database_provider.dart';
import 'package:novel/core/settings/app_settings_service.dart';
import 'package:novel/features/downloads/data/reindex_status.dart';
import 'package:novel/l10n/app_localizations_delegates.dart';
import 'package:novel/l10n/generated/app_localizations.dart';
import 'package:novel/widgets/app_state_banners.dart';

void main() {
  late AppDatabase db;

  setUp(() => db = AppDatabase.forTesting(NativeDatabase.memory()));
  tearDown(() => db.close());

  Widget wrap() => ProviderScope(
    overrides: [databaseProvider.overrideWithValue(db)],
    child: MaterialApp(
      localizationsDelegates: kAppLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: const AppStateBanners(child: Scaffold(body: Text('PAGE CONTENT'))),
    ),
  );

  Future<void> settle(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
  }

  testWidgets('nothing is shown on a normal install', (tester) async {
    // A strip that is always there is just wasted space and stops
    // meaning anything.
    await tester.pumpWidget(wrap());
    await tester.pumpAndSettle();

    expect(find.text('Downloaded only'), findsNothing);
    expect(find.text('Incognito'), findsNothing);
    expect(find.text('PAGE CONTENT'), findsOneWidget);

    await settle(tester);
  });

  testWidgets('each mode shows its own banner', (tester) async {
    await AppSettingsService(db).setDownloadedOnlyMode(true);
    await tester.pumpWidget(wrap());
    await tester.pumpAndSettle();

    expect(find.text('Downloaded only'), findsOneWidget);
    expect(find.text('Incognito'), findsNothing);
    // The page is still there — a banner adds chrome, it doesn't replace
    // the app.
    expect(find.text('PAGE CONTENT'), findsOneWidget);

    await settle(tester);
  });

  testWidgets('both modes stack', (tester) async {
    await AppSettingsService(db).setDownloadedOnlyMode(true);
    await AppSettingsService(db).setIncognitoMode(true);

    await tester.pumpWidget(wrap());
    await tester.pumpAndSettle();

    expect(find.text('Downloaded only'), findsOneWidget);
    expect(find.text('Incognito'), findsOneWidget);

    await settle(tester);
  });

  testWidgets('turning a mode off removes its banner live', (tester) async {
    await AppSettingsService(db).setIncognitoMode(true);
    await tester.pumpWidget(wrap());
    await tester.pumpAndSettle();
    expect(find.text('Incognito'), findsOneWidget);

    await AppSettingsService(db).setIncognitoMode(false);
    await tester.pumpAndSettle();
    expect(find.text('Incognito'), findsNothing);

    await settle(tester);
  });

  group('animation', () {
    testWidgets('the strip grows in rather than snapping', (tester) async {
      await tester.pumpWidget(wrap());
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(find.text('PAGE CONTENT')).dy, 0);

      await AppSettingsService(db).setIncognitoMode(true);
      // Let the Drift stream deliver WITHOUT advancing the clock enough
      // to finish the animation — the setting arriving and the banner
      // opening are two separate things, and only the second is under
      // test here.
      for (
        var i = 0;
        i < 10 && find.text('Incognito').evaluate().isEmpty;
        i++
      ) {
        await tester.pump(const Duration(milliseconds: 1));
      }
      expect(find.text('Incognito'), findsOneWidget);

      final justStarted = tester.getTopLeft(find.text('PAGE CONTENT')).dy;
      await tester.pump(const Duration(milliseconds: 80));
      final partWay = tester.getTopLeft(find.text('PAGE CONTENT')).dy;
      await tester.pumpAndSettle();
      final settled = tester.getTopLeft(find.text('PAGE CONTENT')).dy;

      // Content is pushed down progressively across frames rather than
      // jumping to its final position in one.
      expect(partWay, greaterThan(justStarted));
      expect(
        partWay,
        lessThan(settled),
        reason: 'strip reached full height immediately — no animation',
      );

      await settle(tester);
    });

    testWidgets('a hidden banner is absent from the tree, not just clipped', (
      tester,
    ) async {
      // Clipping or fading would leave the text present — a screen
      // reader would announce a mode that is switched off, and the
      // colour-blind cue would be the only thing distinguishing them.
      await AppSettingsService(db).setIncognitoMode(true);
      await tester.pumpWidget(wrap());
      await tester.pumpAndSettle();
      expect(find.text('Incognito'), findsOneWidget);

      await AppSettingsService(db).setIncognitoMode(false);
      await tester.pumpAndSettle();

      expect(find.text('Incognito'), findsNothing);
      // And the page is back at the top — the collapsed strip leaves no
      // residual inset behind.
      expect(tester.getTopLeft(find.text('PAGE CONTENT')).dy, 0);

      await settle(tester);
    });

    testWidgets('animations are skipped when the OS asks for less motion', (
      tester,
    ) async {
      await AppSettingsService(db).setIncognitoMode(true);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [databaseProvider.overrideWithValue(db)],
          child: MaterialApp(
            localizationsDelegates: kAppLocalizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            // INSIDE MaterialApp: it builds its own MediaQuery from the
            // window, so one wrapped around it would simply be replaced.
            builder: (ctx, child) => MediaQuery(
              data: MediaQuery.of(ctx).copyWith(disableAnimations: true),
              child: child!,
            ),
            home: const AppStateBanners(
              child: Scaffold(body: Text('PAGE CONTENT')),
            ),
          ),
        ),
      );
      // No clock advance: with animations disabled the banner must be at
      // full height on the frame the setting resolves.
      for (
        var i = 0;
        i < 10 && find.text('Incognito').evaluate().isEmpty;
        i++
      ) {
        await tester.pump(const Duration(milliseconds: 1));
      }
      final immediate = tester.getTopLeft(find.text('PAGE CONTENT')).dy;
      expect(immediate, greaterThan(0));
      await tester.pumpAndSettle();
      expect(
        tester.getTopLeft(find.text('PAGE CONTENT')).dy,
        immediate,
        reason: 'still animated despite disableAnimations',
      );

      await settle(tester);
    });
  });

  group('reindex banner', () {
    testWidgets('a fast reindex never flashes a banner', (tester) async {
      // The debounce earning its keep: a strip that appears and vanishes
      // reads as a glitch, and most scans finish instantly.
      await tester.pumpWidget(wrap());
      await tester.pumpAndSettle();

      final container = ProviderScope.containerOf(
        tester.element(find.text('PAGE CONTENT')),
      );
      await container
          .read(reindexStatusProvider.notifier)
          .track(() async => 'done');
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('Checking downloads folder…'), findsNothing);

      await settle(tester);
    });

    testWidgets('a slow reindex explains itself, then clears', (tester) async {
      await tester.pumpWidget(wrap());
      await tester.pumpAndSettle();

      final container = ProviderScope.containerOf(
        tester.element(find.text('PAGE CONTENT')),
      );
      final completer = Completer<void>();
      final run = container
          .read(reindexStatusProvider.notifier)
          .track(() => completer.future);

      // Past the debounce — now it is worth telling the user why the app
      // is busy.
      await tester.pump(kReindexVisibleAfter + const Duration(seconds: 1));
      expect(find.text('Checking downloads folder…'), findsOneWidget);

      completer.complete();
      await run;
      await tester.pump();
      expect(find.text('Checking downloads folder…'), findsNothing);

      await settle(tester);
    });
  });
}
