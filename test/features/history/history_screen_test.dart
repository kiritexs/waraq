// Phase 4.5 tests — HistoryScreen.
//
// Asserts:
//   - Empty state when there are no history entries.
//   - Rows render with novel title + chapter name + Today/Yesterday
//     bucket headers when entries exist.
//   - Clear-history action wipes the table after confirmation.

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
  String url = 'https://example.test/novel/abc',
}) async {
  final novelId = await db
      .into(db.novels)
      .insert(
        NovelsCompanion.insert(sourceId: 'test_plugin', url: url, title: title),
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

      // TWO novels, one per bucket. The feed shows a novel's most
      // recent chapter only, so two chapters of the SAME novel would
      // collapse into one row and the second bucket would never render
      // -- which is the point of `_latestPerNovel`, not a bug to work
      // around here.
      final seeded = await _seedNovel(db);
      final other = await _seedNovel(
        db,
        title: 'Other Novel',
        url: 'https://example.test/novel/xyz',
      );
      final chapterTodayId = await _seedChapter(
        db,
        novelId: seeded.novelId,
        name: 'Chapter 1',
        url: 'https://example.test/ch1',
      );
      final chapterYesterdayId = await _seedChapter(
        db,
        novelId: other.novelId,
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
      // One row per novel, one novel per bucket.
      expect(find.text('Test Novel'), findsOneWidget);
      expect(find.text('Other Novel'), findsOneWidget);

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

  // ── The two swipe tiers ────────────────────────────────────────────
  //
  // How far the swipe goes decides WHAT it removes: past ~30 % takes the
  // chapter (the row falls back to whatever was read before it), past
  // ~70 % takes the novel out of the feed entirely. Both are driven off
  // the same drag, so the mapping from distance to action is the thing
  // worth pinning — a tier that silently does the other one's job is the
  // failure this guards.
  group('swipe tiers', () {
    Future<({AppDatabase db, int older, int newer})> seedTwoRead() async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      final seeded = await _seedNovel(db);
      final older = await _seedChapter(
        db,
        novelId: seeded.novelId,
        name: 'Chapter 1',
        url: 'https://example.test/ch1',
      );
      final newer = await _seedChapter(
        db,
        novelId: seeded.novelId,
        name: 'Chapter 2',
        url: 'https://example.test/ch2',
      );
      final now = DateTime.now();
      await _seedHistory(
        db,
        chapterId: older,
        readAt: now.subtract(const Duration(minutes: 10)),
      );
      await _seedHistory(db, chapterId: newer, readAt: now);
      return (db: db, older: older, newer: newer);
    }

    testWidgets('a medium swipe removes only the chapter, revealing the '
        'one before it', (tester) async {
      final seeded = await seedTwoRead();
      final db = seeded.db;
      addTearDown(db.close);

      await tester.pumpWidget(_wrap(db: db));
      await tester.pumpAndSettle();
      // The feed shows the novel once, at its newest chapter.
      expect(find.text('Chapter 2'), findsOneWidget);
      expect(find.text('Chapter 1'), findsNothing);

      final width = tester.getSize(find.byType(Dismissible).first).width;
      await tester.drag(find.text('Chapter 2'), Offset(width * 0.45, 0));
      await tester.pumpAndSettle();

      // Chapter 2's entry is gone; the row now shows chapter 1 instead of
      // the novel disappearing from history altogether.
      final left = await db.select(db.historyEntries).get();
      expect(left, hasLength(1));
      expect(left.single.chapterId, seeded.older);
      await tester.pumpAndSettle();
      expect(find.text('Chapter 1'), findsOneWidget);

      await _settle(tester);
    });

    testWidgets('a full swipe removes the novel from history', (tester) async {
      final seeded = await seedTwoRead();
      final db = seeded.db;
      addTearDown(db.close);

      await tester.pumpWidget(_wrap(db: db));
      await tester.pumpAndSettle();

      final width = tester.getSize(find.byType(Dismissible).first).width;
      await tester.drag(find.text('Chapter 2'), Offset(width * 0.95, 0));
      await tester.pumpAndSettle();

      // Both entries gone — not just the one that was on screen.
      expect(await db.select(db.historyEntries).get(), isEmpty);
      expect(find.text('Chapter 1'), findsNothing);
      expect(find.text('Chapter 2'), findsNothing);

      await _settle(tester);
    });
  });
}
