// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// The Continue-reading button: solid accent, folds to its icon while a
// list scrolls down, and keeps its name for screen readers when folded.
import 'package:flutter/semantics.dart' show SemanticsAction;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:novel/core/theme/app_theme.dart';
import 'package:novel/widgets/continue_reading_button.dart';

void main() {
  Future<ValueNotifier<bool>> pump(WidgetTester tester) async {
    final extended = ValueNotifier<bool>(true);
    addTearDown(extended.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildLightTheme(),
        home: Scaffold(
          floatingActionButton: ContinueReadingButton(
            label: 'Continue reading',
            icon: Icons.play_arrow_rounded,
            extended: extended,
            onPressed: () {},
          ),
          body: CollapseFabOnScroll(
            extended: extended,
            child: ListView.builder(
              itemCount: 100,
              itemBuilder: (_, i) => SizedBox(height: 60, child: Text('$i')),
            ),
          ),
        ),
      ),
    );
    return extended;
  }

  testWidgets('solid accent with white words', (tester) async {
    await pump(tester);
    final scheme = buildLightTheme().colorScheme;
    final material = tester.widget<Material>(
      find
          .descendant(
            of: find.byType(ContinueReadingButton),
            matching: find.byType(Material),
          )
          .first,
    );
    expect(material.color, scheme.primary);
    final text = tester.widget<Text>(find.text('Continue reading'));
    expect(text.style?.color, scheme.onPrimary);
  });

  testWidgets('folds while scrolling down, unfolds scrolling up', (
    tester,
  ) async {
    final extended = await pump(tester);
    final semantics = tester.ensureSemantics();

    await tester.drag(find.byType(ListView), const Offset(0, -400));
    await tester.pumpAndSettle();
    expect(extended.value, isFalse);
    expect(find.text('Continue reading'), findsNothing);
    // Folded, it is still "Continue reading" to a screen reader.
    expect(find.bySemanticsLabel('Continue reading'), findsOneWidget);

    await tester.drag(find.byType(ListView), const Offset(0, 200));
    await tester.pumpAndSettle();
    expect(extended.value, isTrue);
    expect(find.text('Continue reading'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('a 48 dp target or more', (tester) async {
    final extended = await pump(tester);
    extended.value = false;
    await tester.pumpAndSettle();
    final size = tester.getSize(find.byType(InkWell).first);
    expect(size.height, greaterThanOrEqualTo(48));
    expect(size.width, greaterThanOrEqualTo(48));
  });

  testWidgets('a screen reader can press it, folded or not', (tester) async {
    final semantics = tester.ensureSemantics();
    var pressed = 0;
    final extended = ValueNotifier<bool>(false);
    addTearDown(extended.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildLightTheme(),
        home: Scaffold(
          floatingActionButton: ContinueReadingButton(
            label: 'Continue reading',
            icon: Icons.play_arrow_rounded,
            extended: extended,
            onPressed: () => pressed++,
          ),
        ),
      ),
    );
    final node = tester.getSemantics(find.byType(ContinueReadingButton));
    expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
    tester.semantics.tap(find.semantics.byLabel('Continue reading'));
    await tester.pump();
    expect(pressed, 1);
    semantics.dispose();
  });
}
