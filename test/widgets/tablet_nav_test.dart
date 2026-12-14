// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// The nav at tablet and desktop widths.
//
// Above 600 dp the shell renders a NavigationRail, which is a SEPARATE
// widget tree from the bottom bar — so anything wired into the bottom
// bar alone silently does not exist on a tablet. Two things were:
//
//   * the count badges (Updates, extension updates) — added to
//     `_NavTile` only, so a tablet showed no counts at all;
//   * the label preference — the rail hardcoded icons-only below 840 dp
//     and labels-always above it, whatever the user had chosen.
//
// Tab VISIBILITY was already shared (both layouts read one destination
// list), and this file pins that too so it stays that way.

import 'package:drift/native.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:drift/drift.dart' show Value;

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

  /// Lays out at [width] logical pixels: 700 = collapsed rail,
  /// 1000 = extended rail.
  Future<void> pumpAt(WidgetTester tester, double width) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = Size(width, 1000);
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

  /// A library novel with [count] genuinely-new unread chapters.
  Future<void> seedUpdates(int count) async {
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
    for (var i = 0; i < count; i++) {
      await db
          .into(db.chapters)
          .insert(
            ChaptersCompanion.insert(
              novelId: novelId,
              url: 'https://x.test/n/$i',
              name: 'Chapter $i',
              dateFetch: Value(addedAt.add(const Duration(days: 1))),
            ),
          );
    }
  }

  group('the rail renders at all', () {
    testWidgets('700 dp uses a rail, not a bottom bar', (tester) async {
      await pumpAt(tester, 700);
      expect(find.byType(NavigationRail), findsOneWidget);
      await unmount(tester);
    });
  });

  group('badges', () {
    testWidgets('a tablet shows the Updates count', (tester) async {
      await seedUpdates(3);
      await pumpAt(tester, 700);
      expect(
        find.descendant(
          of: find.byType(NavigationRail),
          matching: find.byType(NavBadgeDot),
        ),
        findsOneWidget,
        reason: 'the count exists on phones only',
      );
      await unmount(tester);
    });

    testWidgets('no badge when there is nothing new', (tester) async {
      await pumpAt(tester, 700);
      expect(find.byType(NavBadgeDot), findsNothing);
      await unmount(tester);
    });
  });

  group('the label preference', () {
    testWidgets('"none" is honoured at desktop width', (tester) async {
      // The case the old code got backwards: above 840 dp it extended
      // the rail, which always draws every label.
      await settings.setNavLabels(NavLabels.none);
      await pumpAt(tester, 1000);
      final rail = tester.widget<NavigationRail>(find.byType(NavigationRail));
      expect(rail.extended, isFalse);
      expect(rail.labelType, NavigationRailLabelType.none);
      await unmount(tester);
    });

    testWidgets('"all" is honoured at tablet width', (tester) async {
      // And the other direction: below 840 dp it forced icons-only.
      await settings.setNavLabels(NavLabels.all);
      await pumpAt(tester, 700);
      final rail = tester.widget<NavigationRail>(find.byType(NavigationRail));
      expect(rail.labelType, NavigationRailLabelType.all);
      await unmount(tester);
    });

    testWidgets('"selected only" shows just the current label', (
      tester,
    ) async {
      await settings.setNavLabels(NavLabels.selectedOnly);
      await pumpAt(tester, 1000);
      final rail = tester.widget<NavigationRail>(find.byType(NavigationRail));
      expect(
        rail.extended,
        isFalse,
        reason: 'an extended rail draws every label',
      );
      expect(rail.labelType, NavigationRailLabelType.selected);
      await unmount(tester);
    });
  });

  group('the screens this session touched', () {
    // Overflow is an exception in a widget test, so simply laying these
    // out at rail widths is the check. Everything new this session was
    // built and eyeballed on a phone.
    testWidgets('Browse lays out at tablet and desktop widths', (
      tester,
    ) async {
      for (final width in [700.0, 1000.0]) {
        await pumpAt(tester, width);
        await tester.tap(find.byIcon(Icons.explore_outlined).first);
        await _settleShell(tester);
        expect(
          tester.takeException(),
          isNull,
          reason: 'Browse overflows at $width dp',
        );
        await unmount(tester);
      }
    });

    testWidgets('the segmented sub-tabs survive a wide rail', (tester) async {
      await pumpAt(tester, 1000);
      await tester.tap(find.byIcon(Icons.explore_outlined).first);
      await _settleShell(tester);
      expect(tester.takeException(), isNull);
      await unmount(tester);
    });
  });

  group('hidden tabs', () {
    testWidgets('hiding Updates removes it from the rail too', (tester) async {
      await settings.setShowUpdatesTab(false);
      await pumpAt(tester, 700);
      final rail = tester.widget<NavigationRail>(find.byType(NavigationRail));
      expect(rail.destinations, hasLength(4));
      await unmount(tester);
    });

    testWidgets('all five show by default', (tester) async {
      await pumpAt(tester, 700);
      final rail = tester.widget<NavigationRail>(find.byType(NavigationRail));
      expect(rail.destinations, hasLength(5));
      await unmount(tester);
    });
  });
}

// Bounded pumps, not pumpAndSettle — see the note in
// `adaptive_shell_back_test.dart`. The Browse tab loads indefinitely
// without a network, and it only used to settle because the download
// service awaited the JS plugin engine and never resolved.
Future<void> _settleShell(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 120));
  }
}
