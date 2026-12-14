// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Phase 4.4 tests — LibraryScreen.
//
// Asserts:
//   - Empty state with "Browse Sources" CTA shows when DB has zero
//     novels with `inLibrary = true`.
//   - Cards render for novels with `inLibrary = true`; novels with
//     `inLibrary = false` are NOT shown (verifies the WHERE clause).
//   - Live updates: toggling a novel into the library via DB triggers
//     a rebuild that adds it to the grid (verifies the Drift stream).

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:novel/core/database/database.dart';
import 'package:novel/core/database/database_provider.dart';
import 'package:novel/features/library/ui/library_screen.dart';
import 'package:novel/l10n/app_localizations_delegates.dart';
import 'package:novel/l10n/generated/app_localizations.dart';
import 'package:novel/widgets/novel_card.dart';

Widget _wrap({required AppDatabase db}) {
  return ProviderScope(
    overrides: [databaseProvider.overrideWithValue(db)],
    child: MaterialApp(
      localizationsDelegates: kAppLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: const LibraryScreen(),
    ),
  );
}

/// Drift's `StreamQueryStore` schedules a cleanup `Timer` when stream
/// subscriptions are cancelled (cancel + a microtask before
/// `markAsClosed`). In the test framework the "no pending timers"
/// invariant runs *before* `addTearDown` callbacks, so closing the DB
/// in tearDown is too late. Unmount the widget tree explicitly at the
/// end of each test that watches a Drift stream so the cleanup Timer
/// fires inside `pumpAndSettle`.
Future<void> _settle(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pumpAndSettle();
}

Future<int> _insertNovel(
  AppDatabase db, {
  required String title,
  required String url,
  required bool inLibrary,
}) {
  return db
      .into(db.novels)
      .insert(
        NovelsCompanion.insert(
          sourceId: 'test_plugin',
          url: url,
          title: title,
          inLibrary: Value(inLibrary),
        ),
      );
}

void main() {
  testWidgets('shows the empty state when no novels have inLibrary=true', (
    tester,
  ) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);

    // Seed a non-library novel — should be filtered out.
    await _insertNovel(
      db,
      title: 'Not Saved',
      url: 'https://example.test/not-saved',
      inLibrary: false,
    );

    await tester.pumpWidget(_wrap(db: db));
    await tester.pumpAndSettle();

    expect(find.text('Your library is empty'), findsOneWidget);
    expect(find.text('Browse Sources'), findsOneWidget);
    expect(find.byType(NovelCard), findsNothing);

    await _settle(tester);
  });

  testWidgets('renders a card per saved novel', (tester) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);

    await _insertNovel(
      db,
      title: 'Saved One',
      url: 'https://example.test/s1',
      inLibrary: true,
    );
    await _insertNovel(
      db,
      title: 'Saved Two',
      url: 'https://example.test/s2',
      inLibrary: true,
    );
    // Mixed in a non-library novel — must NOT appear.
    await _insertNovel(
      db,
      title: 'Not Saved',
      url: 'https://example.test/ns',
      inLibrary: false,
    );

    await tester.pumpWidget(_wrap(db: db));
    await tester.pumpAndSettle();

    expect(find.byType(NovelCard), findsNWidgets(2));
    expect(find.text('Saved One'), findsOneWidget);
    expect(find.text('Saved Two'), findsOneWidget);
    expect(find.text('Not Saved'), findsNothing);

    await _settle(tester);
  });

  testWidgets('Drift stream auto-updates when a novel is added to library', (
    tester,
  ) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);

    await tester.pumpWidget(_wrap(db: db));
    await tester.pumpAndSettle();

    expect(find.text('Your library is empty'), findsOneWidget);

    await _insertNovel(
      db,
      title: 'Newly Added',
      url: 'https://example.test/new',
      inLibrary: true,
    );
    await tester.pumpAndSettle();

    expect(find.text('Your library is empty'), findsNothing);
    expect(find.text('Newly Added'), findsOneWidget);
    expect(find.byType(NovelCard), findsOneWidget);

    await _settle(tester);
  });
}
