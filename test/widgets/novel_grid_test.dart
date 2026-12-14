// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Novel grids at large text: covers keep their 3:4 shape, and a one-line
// title leaves the same cover height as a two-line one beside it.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:novel/core/theme/app_theme.dart';
import 'package:novel/widgets/novel_card.dart';
import 'package:novel/widgets/novel_cover.dart';

void main() {
  Future<void> pumpGrid(WidgetTester tester, double scale) async {
    tester.view.physicalSize = const Size(360, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: buildLightTheme(),
          home: MediaQuery(
            data: MediaQueryData(
              size: const Size(360, 1600),
              textScaler: TextScaler.linear(scale),
            ),
            child: Scaffold(
              body: Builder(
                builder: (context) => GridView(
                  padding: const EdgeInsets.all(16),
                  gridDelegate: NovelGridDelegate.of(context),
                  children: const [
                    NovelCard(title: 'Short'),
                    NovelCard(
                      title:
                          'A much longer title that certainly wraps onto '
                          'a second line',
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  for (final scale in [1.0, 2.0]) {
    testWidgets('at ${scale}x: 3:4 covers, aligned across the row', (
      tester,
    ) async {
      await pumpGrid(tester, scale);
      expect(tester.takeException(), isNull);
      final covers = find.byType(NovelCover);
      expect(covers, findsNWidgets(2));
      final a = tester.getSize(covers.at(0));
      final b = tester.getSize(covers.at(1));
      expect(a.width / a.height, closeTo(3 / 4, 0.02));
      expect(a.height, b.height);
      // Same row.
      expect(
        tester.getTopLeft(covers.at(0)).dy,
        tester.getTopLeft(covers.at(1)).dy,
      );
    });
  }
}
