// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Waiting for work a widget test's fake clock cannot finish on its own.
//
// `testWidgets` runs on a fake clock, which is what makes `pump` fast and
// deterministic. Real file I/O and work on another isolate — a backup is
// decoded with `Isolate.run` — complete only on the REAL event loop, so
// pumping alone waits for them forever. These helpers hand the real loop a
// moment between pumps.

import 'package:flutter_test/flutter_test.dart';

Future<void> _yieldToRealLoop(WidgetTester tester) => tester.runAsync(
  () => Future<void>.delayed(const Duration(milliseconds: 20)),
);

/// Lets pending real work finish, then settles the frame.
Future<void> settleWithRealWork(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await _yieldToRealLoop(tester);
    await tester.pump();
  }
  await tester.pumpAndSettle();
}

/// Pumps, letting real work run too, until [finder] shows up or about two
/// seconds pass. For screens that never settle — an indeterminate progress
/// indicator keeps scheduling frames — wait for what should appear instead.
/// Follow it with an `expect` on [finder]; this does not fail by itself.
Future<void> pumpUntilFound(WidgetTester tester, Finder finder) async {
  for (var i = 0; i < 100 && finder.evaluate().isEmpty; i++) {
    await _yieldToRealLoop(tester);
    await tester.pump();
  }
}
