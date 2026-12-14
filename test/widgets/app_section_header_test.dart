// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:novel/core/theme/app_theme.dart';
import 'package:novel/widgets/app_panel.dart';

void main() {
  Future<Text> header(WidgetTester tester, String label) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildLightTheme(),
        home: Scaffold(body: AppSectionHeader(label)),
      ),
    );
    return tester.widget<Text>(find.byType(Text));
  }

  testWidgets('Latin: all-caps, wide tracking', (tester) async {
    final t = await header(tester, 'Reading');
    expect(t.data, 'READING');
    expect(t.style?.letterSpacing, 1.2);
  });

  testWidgets('Arabic: as written, no tracking, a size up', (tester) async {
    // The report: Arabic headers were the smallest text on the More page,
    // tracked apart letter by letter.
    final t = await header(tester, '\u0642\u0631\u0627\u0621\u062A\u0643');
    final live = Theme.of(tester.element(find.byType(Text))).textTheme;
    expect(t.data, '\u0642\u0631\u0627\u0621\u062A\u0643');
    expect(t.style?.letterSpacing, 0);
    expect(t.style?.fontSize, live.labelMedium?.fontSize);
    expect(
      live.labelMedium!.fontSize!,
      greaterThan(live.labelSmall!.fontSize!),
    );
  });

  testWidgets('it is announced as a heading', (tester) async {
    final semantics = tester.ensureSemantics();
    await header(tester, 'Reading');
    expect(
      tester.getSemantics(find.text('READING')),
      matchesSemantics(label: 'READING', isHeader: true),
    );
    semantics.dispose();
  });
}
