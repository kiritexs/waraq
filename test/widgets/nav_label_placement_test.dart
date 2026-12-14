// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Where a nav destination's name sits, and what that costs.
//
// Placement is a value on `NavLabels` rather than a setting of its own,
// because the two are not independent: five tabs each showing an icon
// AND a label side by side need roughly 450 dp and a phone is 360. It
// fits only because exactly one tab is named. Two separate pickers would
// have offered "every tab" + "beside", which cannot render.
//
// The stacked modes keep equal-width slots so selection never moves a
// neighbour. `beside` deliberately breaks that — the active pill grows
// to admit its label — so these tests pin BOTH behaviours, or a later
// change could "fix" the movement and silently clip the label.

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:novel/app.dart';
import 'package:novel/core/database/database.dart';
import 'package:novel/core/database/database_provider.dart';
import 'package:novel/core/settings/app_settings_service.dart';
import 'package:novel/core/settings/nav_preferences.dart';
import 'package:novel/widgets/adaptive_shell_scaffold.dart';

import '../support/onboarded.dart';

void main() {
  late AppDatabase db;
  late AppSettingsService settings;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    settings = AppSettingsService(db);
  });
  tearDown(() => db.close());

  Future<void> pump(WidgetTester tester) async {
    tester.view.devicePixelRatio = 3.0;
    tester.view.physicalSize = const Size(1080, 2400); // 360 dp wide
    addTearDown(tester.view.reset);
    await seedOnboarded(db);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: const NovelApp(),
      ),
    );
    await _settleShell(tester);
  }

  /// Scoped to the bar — every destination name also appears in its
  /// screen's AppBar, so an unscoped finder matches twice.
  Finder navText(String label) => find.descendant(
    of: find.byKey(appBottomNavKey),
    matching: find.text(label),
  );

  Future<void> unmount(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await _settleShell(tester);
  }

  group('the stored value', () {
    test('round-trips', () async {
      await settings.setNavLabels(NavLabels.besideSelected);
      expect(await settings.getNavLabels(), NavLabels.besideSelected);
    });

    test('an unknown key still falls back to naming every tab', () {
      // Adding a value must not change what a corrupt or older row
      // means.
      expect(NavLabels.fromKey('nonsense'), NavLabels.all);
      expect(NavLabels.fromKey(null), NavLabels.all);
    });

    test('the existing keys are untouched', () {
      // A stored preference from before this option existed must still
      // resolve to what the user picked.
      expect(NavLabels.fromKey('all'), NavLabels.all);
      expect(NavLabels.fromKey('selected'), NavLabels.selectedOnly);
      expect(NavLabels.fromKey('none'), NavLabels.none);
      expect(NavLabels.fromKey('beside'), NavLabels.besideSelected);
    });
  });

  group('what each mode names', () {
    test('beside names only the active tab', () {
      expect(NavLabels.besideSelected.namesEveryTab, isFalse);
      expect(NavLabels.besideSelected.showsSelectedLabel, isTrue);
      expect(NavLabels.besideSelected.isBeside, isTrue);
    });

    test('the stacked modes are not beside', () {
      expect(NavLabels.all.isBeside, isFalse);
      expect(NavLabels.selectedOnly.isBeside, isFalse);
      expect(NavLabels.none.isBeside, isFalse);
    });

    test('none names nothing', () {
      expect(NavLabels.none.showsSelectedLabel, isFalse);
    });
  });

  group('on screen at 360 dp', () {
    testWidgets('beside shows exactly one label', (tester) async {
      await settings.setNavLabels(NavLabels.besideSelected);
      await settings.setNavStyle(NavStyle.floating);
      await pump(tester);

      // Measured on the TILES, not the Text.
      //
      // The label is width-CLIPPED rather than omitted, so every name is
      // in the tree, and `getSize` on the Text returns its natural width
      // whatever the clip allows — 97 px for a label nobody can see.
      // The tile is what actually grows, so that is what to measure.
      final tiles = find.descendant(
        of: find.byKey(appBottomNavKey),
        matching: find.byType(InkWell),
      );
      final widths = <double>[
        for (var i = 0; i < 5; i++) tester.getSize(tiles.at(i)).width,
      ];
      final open = widths.where((w) => w > 60).toList();
      expect(
        open,
        hasLength(1),
        reason: 'expected exactly one expanded tab, got widths $widths',
      );
      // And it is the selected one, which is first.
      expect(widths.first, open.single);
      expect(
        tester.takeException(),
        isNull,
        reason: 'the beside pill overflowed a 360 dp bar',
      );
      await unmount(tester);
    });

    testWidgets('the label fades in AFTER the space opens', (tester) async {
      // Sampled mid-animation, because the complaint was about the
      // transition rather than either end of it.
      //
      // Fading the text on the same value that opens the space puts a
      // half-transparent word inside a half-open clip at the midpoint —
      // two blurry things at once, which reads as a smear. The wipe
      // makes room first and the text arrives over the last two thirds.
      await settings.setNavLabels(NavLabels.besideSelected);
      await pump(tester);

      final tiles = find.descendant(
        of: find.byKey(appBottomNavKey),
        matching: find.byType(InkWell),
      );
      double alphaOf(int i) {
        final t = tester.widget<Text>(
          find.descendant(of: tiles.at(i), matching: find.byType(Text)),
        );
        return t.style?.color?.a ?? 0;
      }

      // Switch to Browse (index 3) and step INTO the transition.
      await tester.tap(tiles.at(3));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));

      final early = alphaOf(3);
      final width = tester.getSize(tiles.at(3)).width;
      expect(
        width,
        greaterThan(46),
        reason: 'the space had not begun to open at all',
      );
      expect(
        early,
        lessThan(0.25),
        reason: 'the text was already $early opaque while still clipped',
      );

      await _settleShell(tester);
      expect(alphaOf(3), closeTo(1.0, 0.01));
      await unmount(tester);
    });

    testWidgets('every tab is big enough to hit, in every mode', (
      tester,
    ) async {
      // Android asks for 48 dp, iOS for 44 pt. The collapsed tiles in
      // `beside` measured 46x40 — under both, in both directions, on
      // four of the five tabs. Nothing looked wrong; they were simply
      // harder to hit than they appeared, which is the kind of defect
      // that never gets reported as one.
      //
      // Checked across ALL modes rather than the one that broke: the
      // stacked layouts pass today and there is no reason a later
      // tightening should be allowed to take them under.
      for (final labels in NavLabels.values) {
        for (final style in NavStyle.values) {
          await settings.setNavLabels(labels);
          await settings.setNavStyle(style);
          await pump(tester);

          final tiles = find.descendant(
            of: find.byKey(appBottomNavKey),
            matching: find.byType(InkWell),
          );
          for (var i = 0; i < tiles.evaluate().length; i++) {
            final size = tester.getSize(tiles.at(i));
            expect(
              size.height,
              greaterThanOrEqualTo(48),
              reason: '${labels.name}/${style.name} tab $i is ${size.height}dp '
                  'tall',
            );
            expect(
              size.width,
              greaterThanOrEqualTo(48),
              reason: '${labels.name}/${style.name} tab $i is ${size.width}dp '
                  'wide',
            );
          }
          await unmount(tester);
        }
      }
    });

    testWidgets('the label is never visible while the clip is moving', (
      tester,
    ) async {
      // The reported weirdness, stated as a property.
      //
      // The label is clipped from its trailing edge, and the fade used
      // to run at the same time as the clip — so you watched the word
      // being eaten a letter at a time while it faded. Staggering the
      // fade only moved how far through that you were when it became
      // visible; it did not stop it happening.
      //
      // So: whenever any text is on screen, the tile it lives in must
      // already be at its full width. Sampled ACROSS the transition,
      // both entering and leaving, because both ends were always fine.
      await settings.setNavLabels(NavLabels.besideSelected);
      await pump(tester);

      final tiles = find.descendant(
        of: find.byKey(appBottomNavKey),
        matching: find.byType(InkWell),
      );
      double alphaOf(int i) {
        final t = tester.widget<Text>(
          find.descendant(of: tiles.at(i), matching: find.byType(Text)),
        );
        return t.style?.color?.a ?? 0;
      }

      // Each tile against ITS OWN settled width: "Browse" is a shorter
      // word than "Library", so one baseline for both compares a tab to
      // a width it never has.
      final settled = <int, double>{0: tester.getSize(tiles.at(0)).width};
      await tester.tap(tiles.at(3));
      await _settleShell(tester);
      settled[3] = tester.getSize(tiles.at(3)).width;

      final bad = <String>[];

      // Now go back, and watch the whole crossing.
      await tester.tap(tiles.at(0));
      await tester.pump();
      for (var ms = 20; ms <= 320; ms += 20) {
        await tester.pump(const Duration(milliseconds: 20));
        for (final i in [0, 3]) {
          final alpha = alphaOf(i);
          // 0.25, not 0.05. The word now slides out from behind the
          // glyph rather than being typed, so it is legitimately in
          // motion while faint — that IS the gesture. What must not
          // happen is a READABLE label sitting in a clip that is still
          // visibly short, which is when partial letters get noticed.
          if (alpha <= 0.25) continue;
          final width = tester.getSize(tiles.at(i)).width;
          if (width < settled[i]! * 0.9) {
            bad.add(
              '${ms}ms tab$i: alpha=${alpha.toStringAsFixed(2)} at '
              '${width.toStringAsFixed(0)}dp of ${settled[i]}',
            );
          }
        }
      }
      expect(
        bad,
        isEmpty,
        reason: 'a readable label inside a clip still well short of its '
            'width — ${bad.join("; ")}',
      );
      await _settleShell(tester);
      await unmount(tester);
    });

    testWidgets('the reveal works in Arabic, right to left', (tester) async {
      // This app is Arabic-first and the reveal is a DIRECTIONAL widget:
      // the clip is anchored to `AlignmentDirectional.centerEnd`, which
      // is the left in RTL. Get that wrong — a hard `Alignment.centerRight`
      // is the easy mistake, and the reference implementation this
      // follows uses exactly that — and the word slides the wrong way,
      // out of the pill instead of out from under the glyph.
      await settings.setNavLabels(NavLabels.besideSelected);
      await settings.setLocale(const Locale('ar'));
      await pump(tester);

      expect(
        Directionality.of(
          tester.element(find.byKey(appBottomNavKey)),
        ),
        TextDirection.rtl,
        reason: 'the bar did not flip, so this proves nothing',
      );
      expect(tester.takeException(), isNull);

      // Exactly one tab expanded, same as LTR.
      final tiles = find.descendant(
        of: find.byKey(appBottomNavKey),
        matching: find.byType(InkWell),
      );
      final widths = <double>[
        for (var i = 0; i < 5; i++) tester.getSize(tiles.at(i)).width,
      ];
      expect(
        widths.where((w) => w > 60),
        hasLength(1),
        reason: 'widths in RTL were $widths',
      );
      // Every tab still reachable.
      for (final w in widths) {
        expect(w, greaterThanOrEqualTo(48));
      }

      // WHICH WAY the word travels, measured mid-reveal.
      //
      // At rest the alignment does not matter — the clip is full, so a
      // hard-coded `Alignment.centerRight` settles identically and a
      // test that only checks widths passes against it. It shows only
      // while the clip is part-open.
      //
      // In RTL the row runs right-to-left, so the glyph is on the right
      // and the clip opens leftward from it. Anchored to the directional
      // END, the text's leading edge tracks the clip and the word
      // extends INTO the tile. Anchored to a literal right, it hangs off
      // the tile's left edge instead — sliding out of the pill rather
      // than out from under the glyph.
      await tester.tap(tiles.at(2));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));

      final tile = tester.getRect(tiles.at(2));
      final text = tester.getRect(
        find.descendant(of: tiles.at(2), matching: find.byType(Text)),
      );
      expect(
        text.left,
        greaterThanOrEqualTo(tile.left - 1),
        reason: 'the label hangs off the tile in RTL — the clip is '
            'anchored to a literal side rather than a directional one '
            '(text ${text.left.toStringAsFixed(1)}, '
            'tile ${tile.left.toStringAsFixed(1)})',
      );
      await _settleShell(tester);
      await unmount(tester);
    });

    testWidgets('the bar is a bar, not the whole screen', (tester) async {
      // An `Align` with a widthFactor and NO heightFactor takes every
      // pixel of height its constraints allow. In a bottom bar that is
      // the entire screen: the tile grew to 776 dp on an 800 dp phone
      // and its radius-99 background became a full-height capsule, so
      // the nav appeared to swallow the page and the selected
      // "indicator" was a stadium.
      //
      // Nothing else caught it. No overflow, no failed finder, every
      // label in the right place, tabs evenly spread — the layout was
      // correct in every respect except its size.
      for (final labels in NavLabels.values) {
        await settings.setNavLabels(labels);
        await pump(tester);
        final bar = tester.getRect(find.byKey(appBottomNavKey));
        expect(
          bar.height,
          lessThan(120),
          reason: '${labels.name}: the bar is ${bar.height}dp tall',
        );
        // And it is really at the bottom, not filling from the top.
        expect(bar.top, greaterThan(600), reason: labels.name);
        await unmount(tester);
      }
    });

    testWidgets('the tabs span the whole bar, not bunched left', (
      tester,
    ) async {
      // The failure this exists for. `Flexible` is LOOSE: each tile took
      // only its natural width and the Row packed them against the
      // leading edge, leaving dead space at the trailing one. No
      // overflow, no clipped label — nothing the earlier tests looked
      // at — and visibly wrong on a phone.
      await settings.setNavLabels(NavLabels.besideSelected);
      await settings.setNavStyle(NavStyle.floating);
      // THREE destinations, not five. With five, the tiles' natural
      // widths happen to nearly fill a 360 dp bar, so the packing bug
      // shifts everything by ~14 px and hides inside any sane
      // threshold. Fewer tabs leaves real dead space — the same bug,
      // made measurable.
      await settings.setShowUpdatesTab(false);
      await settings.setShowHistoryTab(false);
      await pump(tester);

      final bar = tester.getRect(find.byKey(appBottomNavKey));
      final tiles = find.descendant(
        of: find.byKey(appBottomNavKey),
        matching: find.byType(InkWell),
      );
      expect(tiles, findsNWidgets(3));

      final centres = <double>[
        for (var i = 0; i < 3; i++) tester.getCenter(tiles.at(i)).dx,
      ];
      // The last destination must sit in the trailing quarter of the
      // bar. Bunched to the left it lands near the middle.
      expect(
        centres.last,
        greaterThan(bar.left + bar.width * 0.75),
        reason: 'the tabs do not reach the end of the bar',
      );
      // And the spread must cover most of the bar, so this cannot pass
      // by everything sliding the other way instead. Not "the first
      // tile is in the leading quarter" — the SELECTED tile is
      // deliberately the widest, so its centre sits further in than
      // that, and asserting otherwise fails against correct layout.
      expect(
        centres.last - centres.first,
        greaterThan(bar.width * 0.45),
        reason: 'the destinations are crowded into part of the bar',
      );
      await unmount(tester);
    });

    testWidgets('the beside label has room to actually be read', (
      tester,
    ) async {
      // Not overflowing is not the same as being legible. `Flexible`
      // alone stops the overflow by ellipsising, and with five equal
      // slots that leaves ~18 dp for the text — "L…". The active tile
      // gets a bigger share BECAUSE it is the one carrying words, and
      // this is the assertion that pins it; a no-overflow test passes
      // happily against a label clipped to nothing.
      await settings.setNavLabels(NavLabels.besideSelected);
      await pump(tester);

      final width = tester.getSize(navText('Library')).width;
      expect(
        width,
        greaterThan(40),
        reason: 'the label was squeezed to an ellipsis (${width}dp)',
      );
      await unmount(tester);
    });

    testWidgets('naming every tab still fits, stacked', (tester) async {
      await settings.setNavLabels(NavLabels.all);
      await settings.setNavStyle(NavStyle.floating);
      await pump(tester);
      expect(navText('Library'), findsOneWidget);
      expect(navText('Updates'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await unmount(tester);
    });

    testWidgets('none draws no label at all', (tester) async {
      await settings.setNavLabels(NavLabels.none);
      await pump(tester);
      expect(navText('Updates'), findsNothing);
      await unmount(tester);
    });

    testWidgets('beside survives the anchored style too', (tester) async {
      // Placement and container style are independent; the pill must not
      // assume it is floating.
      await settings.setNavLabels(NavLabels.besideSelected);
      await settings.setNavStyle(NavStyle.anchored);
      await pump(tester);
      expect(tester.takeException(), isNull);
      expect(navText('Library'), findsOneWidget);
      await unmount(tester);
    });

    testWidgets('beside holds up with every tab shown', (tester) async {
      // Five destinations is the widest the bar ever gets.
      await settings.setNavLabels(NavLabels.besideSelected);
      await settings.setShowUpdatesTab(true);
      await settings.setShowHistoryTab(true);
      await pump(tester);
      expect(tester.takeException(), isNull);
      await unmount(tester);
    });
  });

  group('a badge still rides the beside pill', () {
    testWidgets('the count renders in beside mode', (tester) async {
      final addedAt = DateTime(2026);
      final id = await db
          .into(db.novels)
          .insert(
            NovelsCompanion.insert(
              sourceId: 'src',
              url: 'https://x.test/n',
              title: 'N',
              inLibrary: const Value(true),
              dateAddedToLibrary: Value(addedAt),
            ),
          );
      await db
          .into(db.chapters)
          .insert(
            ChaptersCompanion.insert(
              novelId: id,
              url: 'https://x.test/n/1',
              name: 'C1',
              dateFetch: Value(addedAt.add(const Duration(days: 1))),
            ),
          );
      await settings.setNavLabels(NavLabels.besideSelected);
      await pump(tester);
      expect(find.text('1'), findsWidgets);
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
