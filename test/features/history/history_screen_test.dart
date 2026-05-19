// Phase 4.5 tests — HistoryScreen.
//
// Asserts:
//   - Empty state when there are no history entries.
//   - Rows render with novel title + chapter name + Today/Yesterday
//     bucket headers when entries exist.
//   - Clear-history action wipes the table after confirmation.

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:novel/core/database/database.dart';
import 'package:novel/core/database/database_provider.dart';
import 'package:novel/features/history/ui/history_screen.dart';
import 'package:novel/l10n/generated/app_localizations.dart';

Future<({AppDatabase db, int novelId})> _seedNovel(
  AppDatabase db, {
  String title = 'Test Novel',
}) async {
  final novelId = await db
      .into(db.novels)
      .insert(
        NovelsCompanion.insert(
          sourceId: 'test_plugin',
          url: 'https://example.test/novel/abc',
          title: title,
        ),
      );
  return (db: db, novelId: novelId);
}

Future<int> _seedChapter(
  AppDatabase db, {
  required int novelId,
  required String name,
  required String url,
}) {
  return db
      .into(db.chapters)
      .insert(ChaptersCompanion.insert(novelId: novelId, url: url, name: name));
}

Future<void> _seedHistory(
  AppDatabase db, {
  required int chapterId,
  required DateTime readAt,
}) {
  return db
      .into(db.historyEntries)
      .insert(
        HistoryEntriesCompanion.insert(chapterId: chapterId, readAt: readAt),
      );
}

Widget _wrap({required AppDatabase db}) {
  return ProviderScope(
    overrides: [databaseProvider.overrideWithValue(db)],
    child: MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: const HistoryScreen(),
    ),
  );
}

/// Drift stream cleanup Timer drain (same pattern as Library tests).
Future<void> _settle(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('renders empty state when no history entries exist', (
    tester,
  ) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);

    await tester.pumpWidget(_wrap(db: db));
    await tester.pumpAndSettle();

    expect(find.text('No reading history yet'), findsOneWidget);
    // No Clear-history button when the feed is empty.
    expect(find.byIcon(Icons.delete_sweep_outlined), findsNothing);

    await _settle(tester);
  });

  testWidgets(
    'renders bucketed rows + clear-history wipes the table after confirm',
    (tester) async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);

      final seeded = await _seedNovel(db);
      final chapterTodayId = await _seedChapter(
        db,
        novelId: seeded.novelId,
        name: 'Chapter 1',
        url: 'https://example.test/ch1',
      );
      final chapterYesterdayId = await _seedChapter(
        db,
        novelId: seeded.novelId,
        name: 'Chapter 2',
        url: 'https://example.test/ch2',
      );

      // Anchor the "yesterday" timestamp to noon-of-yesterday so the
      // assertion can't fall into the "two days ago" bucket when the
      // suite happens to run just after midnight. `now - 26h` was the
      // previous form and tripped at 00:05 local on 2026-05-17.
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final yesterdayNoon = today.subtract(const Duration(hours: 12));
      await _seedHistory(db, chapterId: chapterTodayId, readAt: now);
      await _seedHistory(
        db,
        chapterId: chapterYesterdayId,
        readAt: yesterdayNoon,
      );

      await tester.pumpWidget(_wrap(db: db));
      await tester.pumpAndSettle();

      // Bucket headers + rows.
      expect(find.text('Today'), findsOneWidget);
      expect(find.text('Yesterday'), findsOneWidget);
      expect(find.text('Chapter 1'), findsOneWidget);
      expect(find.text('Chapter 2'), findsOneWidget);
      // Novel title shows once per row (two rows here).
      expect(find.text('Test Novel'), findsNWidgets(2));

      // Tap clear-history → adaptive destructive confirm. Tap the
      // destructive button (label = 'Clear history').
      await tester.tap(find.byIcon(Icons.delete_sweep_outlined));
      await tester.pumpAndSettle();

      // Two "Clear history" texts now visible: the dialog action label
      // and the dialog title still shows 'Clear reading history?' —
      // the destructive button label matches the AppBar tooltip text.
      final confirmButton = find.widgetWithText(FilledButton, 'Clear history');
      expect(confirmButton, findsOneWidget);
      await tester.tap(confirmButton);
      await tester.pumpAndSettle();

      // Feed empty after clear. The chapters table itself is unaffected.
      expect(find.text('No reading history yet'), findsOneWidget);
      final remaining = await db.select(db.historyEntries).get();
      expect(remaining, isEmpty);
      final chapters = await db.select(db.chapters).get();
      expect(chapters.length, 2);

      await _settle(tester);
    },
  );
}
