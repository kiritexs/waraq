// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Shell back-button contract (AdaptiveShellScaffold).
//
// Regression guard for "system back closed the whole app". The shell wraps
// its branches in a `PopScope(canPop:false)` back ladder:
//   - on a non-Library tab, back returns to Library (doesn't exit);
//   - on Library, the first back arms a "press back again" hint and only a
//     second back within 2 s exits.
//
// These pump the REAL app (router + shell) so they exercise the wired
// StatefulShellRoute + PopScope, not a stub.

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:novel/app.dart';
import 'package:novel/core/database/database.dart';
import 'package:novel/core/database/database_provider.dart';
import '../support/onboarded.dart';

Future<void> _pumpApp(WidgetTester tester, AppDatabase db) async {
  await seedOnboarded(db);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [databaseProvider.overrideWithValue(db)],
      child: const NovelApp(),
    ),
  );
  await _settleShell(tester);
}

Future<void> _unmount(WidgetTester tester) async {
  // Drain the Drift stream-cancellation Timer scheduled on unmount.
  await tester.pumpWidget(const SizedBox());
  await _settleShell(tester);
}

void main() {
  testWidgets('back on Library arms the exit hint instead of closing the app', (
    tester,
  ) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    await _pumpApp(tester, db);

    // Lands on Library (empty DB → empty state).
    expect(find.text('Your library is empty'), findsOneWidget);

    // Simulate an Android/desktop system back press.
    await tester.binding.handlePopRoute();
    await tester.pump(); // let the snackbar frame build

    // App did NOT pop — still on Library, now showing the exit hint.
    expect(find.text('Press back again to exit'), findsOneWidget);
    expect(find.text('Your library is empty'), findsOneWidget);

    // Drain the 2 s snackbar timer before teardown.
    await tester.pump(const Duration(seconds: 2));
    await _settleShell(tester);
    await _unmount(tester);
  });

  testWidgets('back on a non-Library tab returns to Library', (tester) async {
    // Wide viewport → the extended NavigationRail with visible text labels
    // (at ≤840 the rail collapses to icons only and labels aren't findable).
    tester.view.physicalSize = const Size(1000, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    await _pumpApp(tester, db);

    // Switch to the Updates tab via the rail.
    await tester.tap(find.text('Updates'));
    await _settleShell(tester);
    expect(find.text('No new chapters'), findsOneWidget);

    // System back → back to Library, not app exit.
    await tester.binding.handlePopRoute();
    await _settleShell(tester);

    expect(find.text('Your library is empty'), findsOneWidget);
    expect(find.text('No new chapters'), findsNothing);

    await _unmount(tester);
  });

  // Flutter runs every PopScope on the page for one press — the shell's
  // too. Library ending its selection must be the WHOLE answer to that
  // press: no exit hint, so a second press doesn't close the app.
  testWidgets('back while selecting on Library only ends the selection', (
    tester,
  ) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    await db
        .into(db.novels)
        .insert(
          NovelsCompanion.insert(
            sourceId: 'src',
            url: 'https://x.test/novel',
            title: 'Picked novel',
            inLibrary: const Value(true),
          ),
        );
    await _pumpApp(tester, db);

    await tester.longPress(find.text('Picked novel'));
    await _settleShell(tester);
    expect(find.text('1 selected'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await _settleShell(tester);

    expect(find.text('1 selected'), findsNothing);
    expect(find.text('Press back again to exit'), findsNothing);
    expect(find.text('Picked novel'), findsOneWidget);

    await tester.pump(const Duration(seconds: 2));
    await _unmount(tester);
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
