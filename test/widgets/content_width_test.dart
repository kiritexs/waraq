// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:novel/widgets/content_width.dart';

void main() {
  test('gutter centres the content, none when it fits', () {
    expect(ContentGutter.of(1440, ContentWidths.list), 300);
    expect(ContentGutter.of(600, ContentWidths.list), 0);
  });

  testWidgets('a list on a wide window: content capped, whole width scrolls', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1600, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ContentGutter(
            builder: (context, gutter) => ListView(
              padding: EdgeInsets.symmetric(horizontal: gutter),
              children: [
                for (var i = 0; i < 40; i++)
                  ListTile(
                    title: Text('Row $i'),
                    trailing: const Icon(Icons.chevron_right),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    final row = tester.getRect(find.byType(ListTile).first);
    expect(row.width, ContentWidths.list);
    expect(row.center.dx, 800);
    // The scrollable itself spans the window, margins included.
    expect(tester.getSize(find.byType(Scrollable)).width, 1600);
  });

  testWidgets('two panes need width AND height', (tester) async {
    Future<bool> at(Size size) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      late bool result;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) {
              result = isTwoPane(context);
              return const SizedBox();
            },
          ),
        ),
      );
      return result;
    }

    addTearDown(tester.view.reset);
    expect(await at(const Size(1280, 800)), isTrue);
    expect(await at(const Size(800, 1280)), isFalse, reason: 'portrait tablet');
    expect(await at(const Size(900, 400)), isFalse, reason: 'landscape phone');
  });
}
