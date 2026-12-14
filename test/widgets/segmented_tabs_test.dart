// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// The segmented control that replaced Browse's underline TabBar.
//
// The properties worth pinning are the ones that would silently break
// the tab bar it replaced: tapping a segment must actually move the
// shared `TabController` (otherwise the body never changes), the
// indicator must track a swipe rather than only a tap, and under Arabic
// the first segment must sit on the RIGHT — an `Alignment` instead of
// an `AlignmentDirectional` would run the whole indicator backwards and
// nothing else in the app would notice.

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:novel/core/theme/app_theme.dart';
import 'package:novel/core/theme/app_color_theme.dart';
import 'package:novel/widgets/segmented_tabs.dart';

void main() {
  Widget wrap({TextDirection direction = TextDirection.ltr}) => MaterialApp(
    home: Directionality(
      textDirection: direction,
      child: DefaultTabController(
        length: 3,
        child: Scaffold(
          body: Column(
            children: [
              Builder(
                builder: (ctx) => SegmentedTabs(
                  controller: DefaultTabController.of(ctx),
                  labels: const ['Sources', 'Extensions', 'Migrate'],
                ),
              ),
              const Expanded(
                child: TabBarView(
                  children: [Text('ONE'), Text('TWO'), Text('THREE')],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  testWidgets('renders every label', (tester) async {
    await tester.pumpWidget(wrap());
    expect(find.text('Sources'), findsOneWidget);
    expect(find.text('Extensions'), findsOneWidget);
    expect(find.text('Migrate'), findsOneWidget);
  });

  testWidgets('tapping a segment drives the shared controller', (tester) async {
    await tester.pumpWidget(wrap());
    expect(find.text('ONE'), findsOneWidget);

    await tester.tap(find.text('Migrate'));
    await tester.pumpAndSettle();

    // The BODY moved, not just the indicator — this is the assertion
    // that would have caught a control that looks right and does
    // nothing.
    expect(find.text('THREE'), findsOneWidget);
    final controller = DefaultTabController.of(
      tester.element(find.text('Migrate')),
    );
    expect(controller.index, 2);
  });

  testWidgets('swiping the body moves the indicator', (tester) async {
    await tester.pumpWidget(wrap());
    await tester.fling(find.text('ONE'), const Offset(-400, 0), 1000);
    await tester.pumpAndSettle();

    final controller = DefaultTabController.of(
      tester.element(find.text('Migrate')),
    );
    expect(controller.index, 1);
  });

  testWidgets('first segment sits on the right under RTL', (tester) async {
    await tester.pumpWidget(wrap(direction: TextDirection.rtl));
    await tester.pumpAndSettle();

    final first = tester.getCenter(find.text('Sources'));
    final last = tester.getCenter(find.text('Migrate'));
    expect(
      first.dx,
      greaterThan(last.dx),
      reason: 'Arabic reads right-to-left; segment order must mirror.',
    );

    // And the thumb must follow. Selecting the LAST tab under RTL should
    // put the indicator on the LEFT edge of the track.
    final trackBefore = tester.getRect(find.byType(SegmentedTabs));
    await tester.tap(find.text('Migrate'));
    await tester.pumpAndSettle();
    final thumb = tester.widget<FractionallySizedBox>(
      find.descendant(
        of: find.byType(SegmentedTabs),
        matching: find.byType(FractionallySizedBox),
      ),
    );
    expect(thumb.alignment, isA<AlignmentDirectional>());
    expect((thumb.alignment as AlignmentDirectional).start, closeTo(1, 0.01));
    expect(trackBefore.width, greaterThan(0));
  });

  testWidgets('the thumb covers ONE segment, not the whole track', (
    tester,
  ) async {
    // This shipped broken and the colour test above passed anyway: the
    // thumb WAS a different colour from the track, it was just painted
    // across all three segments, so the entire control looked selected
    // and only the label colours disagreed. The cause was
    // `Align(widthFactor:)` under `Positioned.fill` — Align cannot size
    // below tight constraints, so the fraction was silently ignored.
    // Colour alone can never catch that; width can.
    await tester.pumpWidget(wrap());
    await tester.pumpAndSettle();

    final track = tester.getRect(
      find.descendant(
        of: find.byType(SegmentedTabs),
        matching: find.byType(Stack),
      ),
    );
    // The FractionallySizedBox itself FILLS the track and aligns its
    // child inside — the child is the thumb.
    final thumb = tester.getRect(
      find.descendant(
        of: find.byType(FractionallySizedBox),
        matching: find.byType(Container),
      ),
    );

    expect(
      thumb.width,
      closeTo(track.width / 3, 1.0),
      reason: 'three labels -> the thumb is one third of the track',
    );
  });

  testWidgets('the thumb travels to the segment you pick', (tester) async {
    await tester.pumpWidget(wrap());
    await tester.pumpAndSettle();

    Rect thumbRect() => tester.getRect(
      find.descendant(
        of: find.byType(FractionallySizedBox),
        matching: find.byType(Container),
      ),
    );
    final start = thumbRect();

    await tester.tap(find.text('Migrate'));
    await tester.pumpAndSettle();
    final end = thumbRect();

    expect(
      end.left,
      greaterThan(start.left),
      reason: 'selecting the last segment moves the thumb right in LTR',
    );
    // And it lands ON the label it belongs to, rather than merely
    // somewhere to the right of where it started.
    expect(
      end.center.dx,
      closeTo(tester.getCenter(find.text('Migrate')).dx, 2.0),
    );
  });

  group('the selected segment is visible in every theme', () {
    // This shipped broken once: the thumb was `surface` on a
    // `surfaceContainerLow` track, and those two tokens are the SAME
    // colour in dark (#0A0A0A) and in AMOLED (both black). The selected
    // tab had no container at all in half the themes and nothing
    // caught it, because every other test only ever asserted on text.
    for (final entry in {
      for (final theme in AppColorTheme.values) ...{
        '${theme.name} light': () => buildLightTheme(theme: theme),
        '${theme.name} dark': () => buildDarkTheme(theme: theme),
        '${theme.name} black': () =>
            buildDarkTheme(theme: theme, pureBlack: true),
      },
    }.entries) {
      testWidgets(entry.key, (tester) async {
        final theme = entry.value();
        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            home: DefaultTabController(
              length: 3,
              child: Scaffold(
                body: Builder(
                  builder: (ctx) => SegmentedTabs(
                    controller: DefaultTabController.of(ctx),
                    labels: const ['A', 'B', 'C'],
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final decorations = tester
            .widgetList<Container>(
              find.descendant(
                of: find.byType(SegmentedTabs),
                matching: find.byType(Container),
              ),
            )
            .map((c) => c.decoration)
            .whereType<BoxDecoration>()
            .toList();
        // [0] is the track, [1] is the thumb.
        final track = decorations.first.color;
        final thumb = decorations[1].color;
        expect(track, isNotNull);
        expect(thumb, isNotNull);
        expect(
          thumb,
          isNot(track),
          reason: 'the selected segment would be invisible in ${entry.key}',
        );
      });
    }
  });
}
