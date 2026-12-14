// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Pull-to-refresh on Browse › Extensions, on a page shorter than the
// viewport — the state you get with no repos synced and no extensions
// installed, and the one moment somebody actually pulls.
//
// A RefreshIndicator only fires when its child OVERSCROLLS, which a
// ListView does not do when its content fits. It works here because a
// ListView with no controller is the PRIMARY scroll view and Flutter
// gives those `AlwaysScrollableScrollPhysics` for free — a default that
// disappears the moment someone attaches a ScrollController. These
// tests pin the behaviour so that change cannot pass silently.

import 'package:drift/native.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:novel/app.dart';
import 'package:novel/core/database/database.dart';
import 'package:novel/core/database/database_provider.dart';

import '../../support/onboarded.dart';

void main() {
  late AppDatabase db;

  setUp(() => db = AppDatabase.forTesting(NativeDatabase.memory()));
  tearDown(() => db.close());

  Future<void> pumpExtensions(WidgetTester tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(400, 2400);
    addTearDown(tester.view.reset);
    await seedOnboarded(db);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: const NovelApp(),
      ),
    );
    // Bounded throughout: the shell and the Browse tab both carry
    // sections that load indefinitely without a network. They only used
    // to settle because `downloadServiceProvider` awaited the JS plugin
    // engine, which never starts in a test — an await since removed,
    // because it made every remove and cancel wait for JavaScript to
    // boot before deleting a file.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byIcon(Icons.explore_outlined).first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    // Sources → Extensions.
    await tester.tap(find.text('Extensions'));
    // Bounded pumps, NOT pumpAndSettle: the Available section spins
    // forever here because its fetch never resolves without a network,
    // and settling waits for an animation that has no end.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  testWidgets('the page really is shorter than the viewport', (tester) async {
    // The precondition the behavioural test depends on. If the content
    // ever grows past the viewport this test fails FIRST, so nobody is
    // left believing the pull is covered when it is only incidentally
    // scrollable.
    await pumpExtensions(tester);
    final position = tester
        .state<ScrollableState>(
          find.descendant(
            of: find.byType(RefreshIndicator),
            matching: find.byType(Scrollable),
          ).first,
        )
        .position;
    expect(
      position.maxScrollExtent,
      0.0,
      reason: 'the page scrolls on its own, so the pull proves nothing',
    );
  });

  testWidgets('the gesture actually reaches the indicator', (tester) async {
    // The behavioural half: drag down on a page with nothing on it and
    // the spinner must appear.
    await pumpExtensions(tester);
    await tester.fling(
      find.byType(RefreshIndicator),
      const Offset(0, 320),
      1000,
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(
      find.byType(RefreshProgressIndicator),
      findsOneWidget,
      reason: 'the pull did not start a refresh',
    );
    await tester.pump(const Duration(seconds: 1));
  });
}
