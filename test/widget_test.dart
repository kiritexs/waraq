// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Smoke test — verify the app boots, the router resolves to the Library
// landing screen, and no exceptions surface during build.
//
// Overrides `databaseProvider` with an in-memory Drift DB so the real
// production connection (which resolves its folder through
// `path_provider`, not usable in `flutter test`) is never
// reached. The Library tab streams from this DB and renders the empty
// state.

import 'package:drift/native.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:novel/app.dart';
import 'package:novel/core/database/database.dart';
import 'package:novel/core/database/database_provider.dart';
import 'support/onboarded.dart';

void main() {
  testWidgets('NovelApp boots and lands on Library', (
    WidgetTester tester,
  ) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);

    await seedOnboarded(db);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: const NovelApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    // Library is the initial route per createAppRouter().
    expect(find.text('Library'), findsAtLeast(1));

    // Drain the Drift stream-cancellation Timer scheduled when the
    // Library `StreamProvider` subscription is cancelled on unmount.
    // Without this the test framework asserts "Timer is still pending".
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
  });
}
