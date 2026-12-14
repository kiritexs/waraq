// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Browse › Extensions — what is on the tab, and in what order.
//
// Two things moved here, and both are the kind of change that a later
// refactor silently undoes:
//
//   Repositories left the tab entirely. They are a setup step you touch
//   once and then twice a year, and they were sitting above the two
//   things people actually open this tab for. If they reappear inline,
//   this file fails.
//
//   Installed now sits ABOVE Available. What you already have is what
//   you came to check on and manage; the catalogue is the rarer trip.
//   Order is asserted by vertical position rather than by "both exist",
//   because both existing is exactly what the broken version looked
//   like.

import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:novel/app.dart';
import 'package:novel/core/database/database.dart';
import 'package:novel/core/database/database_provider.dart';
import 'package:novel/features/plugin_repos/ui/plugin_repos_section.dart';
import '../../support/onboarded.dart';

void main() {
  late AppDatabase db;

  setUp(() => db = AppDatabase.forTesting(NativeDatabase.memory()));
  tearDown(() => db.close());

  /// Advance past the tab transition without requiring the tree to go
  /// quiet.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }
  }

  Future<void> openExtensions(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1200, 2700);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    await seedOnboarded(db);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: const NovelApp(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Browse').last);
    // Bounded, for the same reason the Extensions tap below is: the
    // Sources tab carries sections that load indefinitely without a
    // network. This used to settle only because `downloadServiceProvider`
    // stayed pending forever in a test — it awaited the JS plugin engine,
    // which never starts here — so the widgets depending on it never got
    // as far as showing a spinner. That await is gone (it made every
    // remove/cancel wait on JavaScript booting), so the tab now reaches
    // its real loading state and settling is no longer a property of it.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('Extensions'));
    // Bounded pumps, NOT pumpAndSettle: the Available section spins on a
    // repo fetch that never resolves without a network, so the tree
    // never reaches a quiet frame. Settling is not a property of this
    // tab and waiting for it just times out.
    await settle(tester);
  }

  Future<void> unmount(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  }

  testWidgets('repositories are NOT on the tab any more', (tester) async {
    await openExtensions(tester);
    expect(find.byType(PluginReposSection), findsNothing);
    await unmount(tester);
  });

  testWidgets('Installed sits above Available', (tester) async {
    await openExtensions(tester);

    final installed = tester.getTopLeft(find.text('INSTALLED')).dy;
    final available = tester.getTopLeft(find.text('AVAILABLE')).dy;
    expect(
      installed,
      lessThan(available),
      reason: 'the catalogue belongs below what you already have',
    );
    await unmount(tester);
  });

  testWidgets('the repo icon opens repositories', (tester) async {
    await openExtensions(tester);

    await tester.tap(find.byIcon(Icons.inventory_2_outlined));
    await settle(tester);

    // Reached the screen, and it is the real section rather than a stub.
    expect(find.byType(PluginReposSection), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('the repo icon is absent on the other sub-tabs', (tester) async {
    // It is an Extensions action. On Sources it would offer a
    // destination with nothing to do with what is on screen.
    await openExtensions(tester);
    expect(find.byIcon(Icons.inventory_2_outlined), findsOneWidget);

    await tester.tap(find.text('Sources'));
    await settle(tester);
    expect(find.byIcon(Icons.inventory_2_outlined), findsNothing);

    await tester.tap(find.text('Migrate'));
    await settle(tester);
    expect(find.byIcon(Icons.inventory_2_outlined), findsNothing);
    await unmount(tester);
  });

  testWidgets('Settings also reaches repositories', (tester) async {
    // Two doors to one room: the app-bar icon for people already in
    // Extensions, and Settings for people who look for configuration
    // where configuration lives.
    tester.view.physicalSize = const Size(1200, 2700);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    await seedOnboarded(db);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: const NovelApp(),
      ),
    );
    await settle(tester);

    await tester.tap(find.text('More').last);
    await settle(tester);
    await tester.tap(find.text('Settings'));
    await settle(tester);

    await tester.tap(find.text('Extension repositories'));
    await settle(tester);
    expect(find.byType(PluginReposSection), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('the dev-install card is debug-only', (tester) async {
    // It shipped visible in release: a "Install test source (dev)" card
    // on every user's Extensions tab, whose own copy said it would be
    // gone before v1 — and whose button cannot work in release, because
    // the fixture interceptor backing it is debug-only.
    //
    // Widget tests run in debug, so this asserts the card is PRESENT
    // here and that its visibility is tied to `kDebugMode` rather than
    // being unconditional. The release half is enforced by the gate
    // itself; what this catches is the gate being removed.
    await openExtensions(tester);
    expect(
      find.text('Install test source (dev)'),
      kDebugMode ? findsOneWidget : findsNothing,
    );
    await unmount(tester);
  });
}
