// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// showCoverPreview — the full-screen zoomable cover viewer.
//
// Exercised via the no-image path (no novelId/coverUrl → static fallback
// icon) so there's no network fetch or async image decode to make the test
// flaky. Asserts the viewer opens with an InteractiveViewer + close button
// and dismisses via both the close button and a scrim tap.

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:novel/widgets/image_preview.dart';

Widget _host() => ProviderScope(
  child: MaterialApp(
    home: Scaffold(
      body: Builder(
        builder: (context) => Center(
          child: ElevatedButton(
            onPressed: () => showCoverPreview(context, title: 'Cover'),
            child: const Text('open'),
          ),
        ),
      ),
    ),
  ),
);

void main() {
  testWidgets('opens a zoomable viewer and closes via the close button', (
    tester,
  ) async {
    await tester.pumpWidget(_host());

    expect(find.byType(InteractiveViewer), findsNothing);

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.byType(InteractiveViewer), findsOneWidget);
    expect(find.byIcon(Icons.close), findsOneWidget);

    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();
    expect(find.byType(InteractiveViewer), findsNothing);
  });

  testWidgets('tapping the scrim dismisses the preview', (tester) async {
    await tester.pumpWidget(_host());

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.byType(InteractiveViewer), findsOneWidget);

    // A plain tap on the viewer (no drag) falls through to the dismiss
    // handler instead of being consumed as a zoom gesture.
    await tester.tap(find.byType(InteractiveViewer));
    await tester.pumpAndSettle();
    expect(find.byType(InteractiveViewer), findsNothing);
  });
}
