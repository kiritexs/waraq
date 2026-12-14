// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// The configurable bottom nav.
//
// The dangerous change here is that the visible destination list is now
// FILTERED, so a tile's position in the row is no longer its branch
// index. Hide Updates and the third tile is still branch 3 (Browse)
// while sitting in slot 2 — an off-by-one nobody would notice until
// they tapped History and landed on Updates. That is what most of this
// file is about.
//
// The other property worth pinning: hiding a tab must never lose the
// screen. A visibility switch promises to hide a button, not to delete
// a feature.

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:novel/app.dart';
import 'package:novel/core/database/database.dart';
import 'package:novel/core/database/database_provider.dart';
import 'package:novel/features/updates/data/updates_providers.dart';
import 'package:novel/core/settings/app_settings_service.dart';
import 'package:novel/core/settings/nav_preferences.dart';
import 'package:novel/widgets/nav_badges.dart';
import '../support/onboarded.dart';

void main() {
  late AppDatabase db;
  late AppSettingsService settings;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    settings = AppSettingsService(db);
  });
  tearDown(() => db.close());

  Future<void> pumpApp(WidgetTester tester) async {
    // A PHONE viewport. The default test window is 800px wide, which is
    // past the 600dp breakpoint — every one of these would silently
    // exercise the NavigationRail instead of the bottom bar they are
    // named after.
    tester.view.physicalSize = const Size(1200, 2700);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    await seedOnboarded(db);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          // Fixed 2026 dates: the Updates window must not be measured
          // from the real clock.
          updatesCutoffProvider.overrideWithValue(DateTime(2025)),
        ],
        child: const NovelApp(),
      ),
    );
    await _settleShell(tester);
  }

  Future<void> unmount(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await _settleShell(tester);
  }

  testWidgets('all five destinations show by default', (tester) async {
    await pumpApp(tester);
    for (final name in ['Library', 'Updates', 'History', 'Browse', 'More']) {
      expect(find.text(name), findsWidgets, reason: '$name should be in view');
    }
    await unmount(tester);
  });

  testWidgets('hiding Updates removes only that destination', (tester) async {
    await settings.setShowUpdatesTab(false);
    await pumpApp(tester);

    expect(find.text('Updates'), findsNothing);
    for (final name in ['Library', 'History', 'Browse', 'More']) {
      expect(find.text(name), findsWidgets, reason: '$name must survive');
    }
    await unmount(tester);
  });

  testWidgets('with Updates hidden, History still opens History', (
    tester,
  ) async {
    // THE off-by-one. History is branch 2 but now sits in slot 1, so a
    // nav that passed its display index would land on Updates — a
    // screen the user just said they didn't want.
    await settings.setShowUpdatesTab(false);
    await pumpApp(tester);

    await tester.tap(find.text('History').last);
    await _settleShell(tester);

    expect(find.text('No reading history yet'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('with both hidden, Browse still opens Browse', (tester) async {
    // Two removed: Browse is branch 3 sitting in slot 1.
    await settings.setShowUpdatesTab(false);
    await settings.setShowHistoryTab(false);
    await pumpApp(tester);

    await tester.tap(find.text('Browse').last);
    await _settleShell(tester);

    // Browse's own sub-tabs are the proof we're on the right branch.
    expect(find.text('Extensions'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('a hidden tab is still reachable from More', (tester) async {
    // Hiding must demote the destination, not delete it.
    await settings.setShowHistoryTab(false);
    await pumpApp(tester);

    await tester.tap(find.text('More').last);
    await _settleShell(tester);
    expect(find.text('History'), findsOneWidget);

    await tester.tap(find.text('History'));
    await _settleShell(tester);
    expect(find.text('No reading history yet'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('More does NOT duplicate a tab that is visible', (tester) async {
    // Both tabs on: More must not list them, or the same destination
    // appears twice one tap apart.
    await pumpApp(tester);
    await tester.tap(find.text('More').last);
    await _settleShell(tester);

    // Only the nav's own label remains.
    expect(find.text('History'), findsOneWidget);
    expect(find.text('Updates'), findsOneWidget);
    await unmount(tester);
  });

  group('label density', () {
    testWidgets('selected-only names just the current destination', (
      tester,
    ) async {
      await settings.setNavLabels(NavLabels.selectedOnly);
      await pumpApp(tester);

      expect(find.text('Library'), findsWidgets);
      expect(find.text('Browse'), findsNothing);
      await unmount(tester);
    });

    testWidgets('none hides every label but keeps them for a reader', (
      tester,
    ) async {
      await settings.setNavLabels(NavLabels.none);
      await pumpApp(tester);

      expect(find.text('Browse'), findsNothing);
      // A bare glyph needs its accessible name MORE than a labelled one,
      // so the Semantics label must survive the label going away.
      expect(
        find.bySemanticsLabel('Browse'),
        findsOneWidget,
        reason: 'icon-only must still be announced',
      );
      await unmount(tester);
    });
  });

  group('style', () {
    testWidgets('anchored is the default', (tester) async {
      expect(await settings.getNavStyle(), NavStyle.anchored);
    });

    testWidgets('switching to floating keeps every destination', (
      tester,
    ) async {
      await settings.setNavStyle(NavStyle.floating);
      await pumpApp(tester);
      for (final name in ['Library', 'Updates', 'History', 'Browse', 'More']) {
        expect(find.text(name), findsWidgets);
      }
      await unmount(tester);
    });
  });

  group('badges', () {
    /// Seeds [count] chapters that are genuinely NEW: fetched after the
    /// novel was added to the library, which is what the Updates screen
    /// lists and therefore what the badge counts.
    ///
    /// These used to be seeded with no dates at all, which is the shape
    /// of a BACKLOG — and the badge counted them, because it counted
    /// every unread chapter in the library rather than the updates. So
    /// this helper was pinning the defect: a library of any size wore a
    /// permanent "99+" over an Updates screen with nothing on it.
    Future<void> seedUnread(int count, {bool asBacklog = false}) async {
      final addedAt = DateTime(2026, 1, 1);
      final novelId = await db
          .into(db.novels)
          .insert(
            NovelsCompanion.insert(
              sourceId: 'src',
              url: 'https://x.test/n',
              title: 'A Novel',
              inLibrary: const Value(true),
              dateAddedToLibrary: Value(addedAt),
            ),
          );
      final fetched = asBacklog
          ? addedAt.subtract(const Duration(days: 30))
          : addedAt.add(const Duration(days: 30));
      for (var i = 0; i < count; i++) {
        await db
            .into(db.chapters)
            .insert(
              ChaptersCompanion.insert(
                novelId: novelId,
                url: 'https://x.test/n/$i',
                name: 'Chapter $i',
                dateFetch: Value(fetched),
              ),
            );
      }
    }

    testWidgets('no badge when there is nothing unread', (tester) async {
      // A badge reading "0" is a permanent dot that teaches the eye to
      // ignore the corner where the real ones appear.
      await pumpApp(tester);
      expect(find.byType(NavBadgeDot), findsNothing);
      await unmount(tester);
    });

    testWidgets('unread chapters put a count on Updates', (tester) async {
      await seedUnread(3);
      await pumpApp(tester);
      expect(find.byType(NavBadgeDot), findsOneWidget);
      // Scoped to the badge: the library grid also shows an unread
      // count on the cover, so a bare text finder matches twice.
      expect(
        find.descendant(of: find.byType(NavBadgeDot), matching: find.text('3')),
        findsOneWidget,
      );
      await unmount(tester);
    });

    testWidgets('an unread BACKLOG puts no badge on Updates', (tester) async {
      // The reported bug, at the nav level: 300 unread chapters the
      // user never read, none of them new, and a "99+" pointing at an
      // empty Updates screen that offered no way to clear it.
      await seedUnread(300, asBacklog: true);
      await pumpApp(tester);
      expect(
        find.byType(NavBadgeDot),
        findsNothing,
        reason: 'the badge counted the backlog instead of the updates',
      );
      await unmount(tester);
    });

    testWidgets('a novel OUT of the library is not counted', (tester) async {
      // The badge answers "is there anything new to read", which is a
      // question about the library, not about every row in the database.
      await db
          .into(db.novels)
          .insert(
            NovelsCompanion.insert(
              sourceId: 'src',
              url: 'https://x.test/other',
              title: 'Browsed once',
            ),
          );
      await db
          .into(db.chapters)
          .insert(
            ChaptersCompanion.insert(
              novelId: 1,
              url: 'https://x.test/other/1',
              name: 'Chapter 1',
            ),
          );
      await pumpApp(tester);
      expect(find.byType(NavBadgeDot), findsNothing);
      await unmount(tester);
    });

    testWidgets('the count caps at 99+', (tester) async {
      await seedUnread(120);
      await pumpApp(tester);
      expect(
        find.descendant(
          of: find.byType(NavBadgeDot),
          matching: find.text('99+'),
        ),
        findsOneWidget,
      );
      await unmount(tester);
    });

    testWidgets('opening Updates clears its badge (Mihon: unseen updates)', (
      tester,
    ) async {
      // The report: the count stayed on the tab after the user opened it.
      // It counts what arrived since the last look, so the look clears it.
      await seedUnread(3);
      await pumpApp(tester);
      expect(find.byType(NavBadgeDot), findsOneWidget);

      // Not pumpAndSettle: Updates shows a spinner until its stream
      // emits. Wait for the badge itself instead.
      Future<void> untilNoBadge() async {
        for (var i = 0; i < 50 && find.byType(NavBadgeDot).evaluate().isNotEmpty; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)),
          );
          await tester.pump();
        }
      }

      await tester.tap(find.text('Updates').last);
      await untilNoBadge();
      // Not on the tab being looked at...
      expect(find.byType(NavBadgeDot), findsNothing);

      // ...and still gone after leaving it: the look was recorded.
      await tester.tap(find.text('Library').last);
      for (var i = 0; i < 10; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump();
      }
      expect(find.byType(NavBadgeDot), findsNothing);
      await unmount(tester);
    });

    testWidgets('hiding Updates takes its badge with it', (tester) async {
      await seedUnread(3);
      await settings.setShowUpdatesTab(false);
      await pumpApp(tester);
      expect(find.byType(NavBadgeDot), findsNothing);
      await unmount(tester);
    });
  });
}

// Bounded pumps, not pumpAndSettle.
//
// The shell's tabs carry sections that load indefinitely without a
// network. They only used to reach a quiet frame because
// `downloadServiceProvider` awaited the JS plugin engine, which never
// starts in a test — so everything downstream of it stayed pending and
// never got as far as showing a spinner. That await is gone: it made
// every remove, cancel and status read wait for JavaScript to boot,
// which froze the UI for seconds on the first "Remove download".
Future<void> _settleShell(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 120));
  }
}
