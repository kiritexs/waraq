// Phase 4.5 tests — HistoryScreen.
//
// Asserts:
//   - Empty state when there are no history entries.
//   - Rows render with novel title + chapter name + Today/Yesterday
//     bucket headers when entries exist.
//   - Clear-history action wipes the table after confirmation.

import 'dart:async';
import 'package:drift/native.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:novel/core/database/database.dart';
import 'package:novel/core/database/database_provider.dart';
import 'package:novel/features/history/data/history_providers.dart';
import 'package:novel/features/history/ui/history_screen.dart';
import 'package:novel/l10n/app_localizations_delegates.dart';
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

Widget _wrap({
  required AppDatabase db,
  Locale? locale,
  List<Override> overrides = const [],
}) {
  return ProviderScope(
    overrides: [databaseProvider.overrideWithValue(db), ...overrides],
    child: MaterialApp(
      localizationsDelegates: kAppLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: locale,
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

  // ── The non-gesture route ──────────────────────────────────────────
  //
  // Swipe-to-remove cannot be the ONLY way in: it is invisible until you
  // try it, unusable with a screen reader, and WCAG 2.5.1 requires a
  // single-pointer alternative to a path-based gesture. These pin that
  // the alternative exists and reaches the same two scopes.
  group('explicit remove control', () {
    testWidgets('every row offers a non-swipe way to remove', (tester) async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final seeded = await _seedNovel(db);
      final chapterId = await _seedChapter(
        db,
        novelId: seeded.novelId,
        name: 'Chapter 1',
        url: 'https://example.test/ch1',
      );
      await _seedHistory(db, chapterId: chapterId, readAt: DateTime.now());

      await tester.pumpWidget(_wrap(db: db));
      await tester.pumpAndSettle();

      // Both scopes, each its own single-pointer target, rather than
      // implied by how far you happen to drag.
      expect(find.byIcon(Icons.delete_outline), findsOneWidget);
      expect(find.byIcon(Icons.delete_forever_outlined), findsOneWidget);

      await _settle(tester);
    });

    testWidgets('choosing "this chapter" removes exactly that entry', (
      tester,
    ) async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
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
        readAt: now.subtract(const Duration(minutes: 5)),
      );
      await _seedHistory(db, chapterId: newer, readAt: now);

      await tester.pumpWidget(_wrap(db: db));
      await tester.pumpAndSettle();
      expect(find.text('Chapter 2'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.delete_outline));
      await tester.pumpAndSettle();

      // Falls back to the chapter read before it, exactly like the
      // medium swipe — the two routes share one handler.
      expect(find.text('Chapter 1'), findsOneWidget);
      final left = await db.select(db.historyEntries).get();
      expect(left, hasLength(1));
      expect(left.single.chapterId, older);

      await _settle(tester);
    });
  });

  // ── Where the actions sit ──────────────────────────────────────────
  //
  // The frequent, undoable action takes the OUTERMOST target because it
  // is the easiest to hit one-handed; the novel-wide delete sits inboard
  // so it takes intent. Expressed as child ORDER, never a hardcoded
  // side — under RTL the row mirrors, and a fixed side would put the
  // destructive one under the thumb in the locale this app is for.
  group('action placement', () {
    Future<AppDatabase> seedOne() async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      final seeded = await _seedNovel(db);
      final chapterId = await _seedChapter(
        db,
        novelId: seeded.novelId,
        name: 'Chapter 1',
        url: 'https://example.test/ch1',
      );
      await _seedHistory(db, chapterId: chapterId, readAt: DateTime.now());
      return db;
    }

    testWidgets('the chapter action is the outermost target (LTR)', (
      tester,
    ) async {
      final db = await seedOne();
      addTearDown(db.close);
      await tester.pumpWidget(_wrap(db: db, locale: const Locale('en')));
      await tester.pumpAndSettle();

      final chapter = tester.getCenter(find.byIcon(Icons.delete_outline));
      final novel = tester.getCenter(
        find.byIcon(Icons.delete_forever_outlined),
      );
      expect(
        chapter.dx,
        greaterThan(novel.dx),
        reason: 'the destructive action is nearer the thumb than the safe one',
      );

      await _settle(tester);
    });

    testWidgets('and mirrors under RTL rather than staying right', (
      tester,
    ) async {
      // The real check: if the order were hardcoded to a side, Arabic
      // would hand the thumb the novel-wide delete.
      final db = await seedOne();
      addTearDown(db.close);
      await tester.pumpWidget(_wrap(db: db, locale: const Locale('ar')));
      await tester.pumpAndSettle();

      final chapter = tester.getCenter(find.byIcon(Icons.delete_outline));
      final novel = tester.getCenter(
        find.byIcon(Icons.delete_forever_outlined),
      );
      expect(
        chapter.dx,
        lessThan(novel.dx),
        reason: 'the row did not mirror — the side is hardcoded somewhere',
      );

      await _settle(tester);
    });

    testWidgets('both targets clear the 44dp floor', (tester) async {
      // Apple asks 44x44, Material 48x48dp. `visualDensity: compact`
      // landed around 40 and was under both.
      final db = await seedOne();
      addTearDown(db.close);
      await tester.pumpWidget(_wrap(db: db));
      await tester.pumpAndSettle();

      for (final icon in [
        Icons.delete_outline,
        Icons.delete_forever_outlined,
      ]) {
        final size = tester.getSize(
          find.ancestor(
            of: find.byIcon(icon),
            matching: find.byType(IconButton),
          ),
        );
        expect(size.width, greaterThanOrEqualTo(44.0), reason: '$icon width');
        expect(size.height, greaterThanOrEqualTo(44.0), reason: '$icon height');
      }

      await _settle(tester);
    });
  });

  // ── Selection mode ───────────────────────────────
  //
  // The per-row buttons only ever scale to one row. Clearing three
  // novels meant six taps and six confirmations, or the AppBar's
  // clear-everything — nothing in between. Long-press opens a mode
  // where the scope is picked ONCE, in words, for the whole selection.
  group('selection mode', () {
    /// Seeds [count] novels, one read chapter each.
    Future<AppDatabase> seedNovels(int count) async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      for (var n = 0; n < count; n++) {
        final seeded = await _seedNovel(db, title: 'Novel $n', url: '/n$n');
        final chapterId = await _seedChapter(
          db,
          novelId: seeded.novelId,
          name: 'Chapter of $n',
          url: 'https://example.test/n$n/c1',
        );
        await _seedHistory(
          db,
          chapterId: chapterId,
          readAt: DateTime.now().subtract(Duration(minutes: n)),
        );
      }
      return db;
    }

    testWidgets('a long press starts it and a tap adds to it', (tester) async {
      final db = await seedNovels(3);
      addTearDown(db.close);
      await tester.pumpWidget(_wrap(db: db));
      await tester.pumpAndSettle();

      await tester.longPress(find.text('Novel 0'));
      await tester.pumpAndSettle();
      expect(
        find.text('1 selected'),
        findsOneWidget,
        reason: 'long press did not open selection',
      );

      // A plain tap now picks rather than opening the reader.
      await tester.tap(find.text('Novel 1'));
      await tester.pumpAndSettle();
      expect(find.text('2 selected'), findsOneWidget);

      // And tapping a picked row again lets it go.
      await tester.tap(find.text('Novel 1'));
      await tester.pumpAndSettle();
      expect(find.text('1 selected'), findsOneWidget);

      await _settle(tester);
    });

    testWidgets('the per-row buttons step aside while selecting', (
      tester,
    ) async {
      // Two scopes per row PLUS a scope switch for the selection would
      // be two ways to answer the same question on one screen.
      final db = await seedNovels(2);
      addTearDown(db.close);
      await tester.pumpWidget(_wrap(db: db));
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.delete_outline), findsNWidgets(2));

      await tester.longPress(find.text('Novel 0'));
      await tester.pumpAndSettle();

      expect(
        find.byIcon(Icons.delete_forever_outlined),
        findsNothing,
        reason: 'the per-row novel action is still on screen',
      );
      await _settle(tester);
    });

    testWidgets('removing the picked rows takes only those entries', (
      tester,
    ) async {
      final db = await seedNovels(3);
      addTearDown(db.close);
      await tester.pumpWidget(_wrap(db: db));
      await tester.pumpAndSettle();

      await tester.longPress(find.text('Novel 0'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Novel 2'));
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(FilledButton, 'Remove'));
      await tester.pumpAndSettle();

      final left = await readHistoryFeed(db);
      expect(left.map((r) => r.novel.title), [
        'Novel 1',
      ], reason: 'the wrong rows were removed');
      // And the mode closes itself once there is nothing selected.
      expect(find.textContaining('selected'), findsNothing);

      await _settle(tester);
    });

    testWidgets('the novel scope takes everything those novels wrote', (
      tester,
    ) async {
      // One picked row, but the novel behind it has TWO entries in the
      // feed. Chapter scope would leave the other; novel scope must not.
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final seeded = await _seedNovel(db, title: 'Doomed', url: '/doomed');
      for (var i = 0; i < 2; i++) {
        final chapterId = await _seedChapter(
          db,
          novelId: seeded.novelId,
          name: 'Chapter $i',
          url: 'https://example.test/doomed/c$i',
        );
        await _seedHistory(
          db,
          chapterId: chapterId,
          readAt: DateTime.now().subtract(Duration(minutes: i)),
        );
      }
      final other = await _seedNovel(db, title: 'Spared', url: '/spared');
      final spared = await _seedChapter(
        db,
        novelId: other.novelId,
        name: 'Only chapter',
        url: 'https://example.test/spared/c1',
      );
      await _seedHistory(
        db,
        chapterId: spared,
        readAt: DateTime.now().subtract(const Duration(hours: 1)),
      );

      await tester.pumpWidget(_wrap(db: db));
      await tester.pumpAndSettle();

      await tester.longPress(find.text('Doomed').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Their whole novels'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Remove'));
      await tester.pumpAndSettle();

      final left = await readHistoryFeed(db);
      expect(left.map((r) => r.novel.title), [
        'Spared',
      ], reason: "the novel's other entry survived the novel-scope remove");

      await _settle(tester);
    });

    testWidgets('leaving the mode mid-delete still offers Undo', (
      tester,
    ) async {
      // The delete is not instant — it is a transaction on a database
      // that now lives on a background isolate — and the contextual bar
      // is unmounted the moment the selection empties. So the user can
      // tap X, or press back, while their own removal is still in
      // flight.
      //
      // When that happened, the handler reached for a provider off `ref`
      // AFTER the await. Riverpod asserts the element is not disposed,
      // so it threw — out of an unawaited gesture callback, taking the
      // SnackBar with it. The delete had already committed. The user
      // pressed cancel and got an irreversible removal with no way back.
      final db = await seedNovels(3);
      addTearDown(db.close);

      // Holds the delete open so the test can act during it.
      final gate = Completer<void>();
      final deleted = <HistoryEntity>[];

      await tester.pumpWidget(
        _wrap(
          db: db,
          overrides: [
            deleteHistoryEntriesProvider.overrideWithValue((
              Set<int> ids,
            ) async {
              final rows = await (db.select(
                db.historyEntries,
              )..where((t) => t.id.isIn(ids))).get();
              await gate.future;
              await (db.delete(
                db.historyEntries,
              )..where((t) => t.id.isIn(ids))).go();
              deleted.addAll(rows);
              return rows;
            }),
          ],
        ),
      );
      await tester.pumpAndSettle();

      await tester.longPress(find.text('Novel 0'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Novel 1'));
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(FilledButton, 'Remove'));
      await tester.pump();

      // The user changes their mind while it is still running.
      await tester.tap(find.byIcon(Icons.close));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('selected'),
        findsNothing,
        reason: 'the bar should be gone — that is the whole point',
      );

      // Now the delete lands, against an unmounted bar.
      gate.complete();
      await tester.pumpAndSettle();

      expect(deleted, hasLength(2), reason: 'the delete did commit');
      expect(
        find.text('Undo'),
        findsOneWidget,
        reason:
            'the removal committed but the Undo never appeared — the '
            'handler threw after the await',
      );

      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();
      expect(
        await readHistoryFeed(db),
        hasLength(3),
        reason: 'Undo did not put the removed rows back',
      );

      await _settle(tester);
    });

    testWidgets('an entry that leaves the feed is dropped from the pick', (
      tester,
    ) async {
      // The feed shows the LATEST entry per novel, so reading another
      // chapter of a picked novel inserts a new row and hides the picked
      // one. Unpruned, the bar kept counting an id nothing could show —
      // and novel-scope Remove, which resolves novels by looking the id
      // up IN THE FEED, then found none and silently did nothing.
      final db = await seedNovels(2);
      addTearDown(db.close);
      await tester.pumpWidget(_wrap(db: db));
      await tester.pumpAndSettle();

      await tester.longPress(find.text('Novel 0'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Novel 1'));
      await tester.pumpAndSettle();
      expect(find.text('2 selected'), findsOneWidget);

      // Novel 0 is read again, at a different chapter.
      final novel0 = (await db.select(db.novels).get()).firstWhere(
        (n) => n.title == 'Novel 0',
      );
      final newer = await _seedChapter(
        db,
        novelId: novel0.id,
        name: 'A later chapter',
        url: 'https://example.test/n0/c2',
      );
      await _seedHistory(
        db,
        chapterId: newer,
        readAt: DateTime.now().add(const Duration(minutes: 5)),
      );
      await tester.pumpAndSettle();

      expect(
        find.text('1 selected'),
        findsOneWidget,
        reason: 'the stale id is still being counted',
      );
      await _settle(tester);
    });

    testWidgets('the destructive scope does not stay armed', (tester) async {
      // Both scopes share the word "Remove"; only the icon differs. A
      // scope left on "their whole novels" from a previous selection
      // turns the next ordinary removal into a novel-wide wipe on a
      // button that looks identical.
      final db = await seedNovels(3);
      addTearDown(db.close);
      await tester.pumpWidget(_wrap(db: db));
      await tester.pumpAndSettle();

      await tester.longPress(find.text('Novel 0'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Their whole novels'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Remove'));
      await tester.pumpAndSettle();

      // Next selection must open on the safe scope.
      await tester.longPress(find.text('Novel 1'));
      await tester.pumpAndSettle();
      final segmented = tester.widget<SegmentedButton<HistoryRemoveScope>>(
        find.byType(SegmentedButton<HistoryRemoveScope>),
      );
      expect(
        segmented.selected.single,
        HistoryRemoveScope.chapters,
        reason: 'the novel-wide scope stayed armed for the next removal',
      );

      await _settle(tester);
    });

    testWidgets('and a bulk remove is undoable in one go', (tester) async {
      final db = await seedNovels(3);
      addTearDown(db.close);
      await tester.pumpWidget(_wrap(db: db));
      await tester.pumpAndSettle();

      await tester.longPress(find.text('Novel 0'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Novel 1'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Remove'));
      await tester.pumpAndSettle();

      expect(await readHistoryFeed(db), hasLength(1));
      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();

      expect(
        await readHistoryFeed(db),
        hasLength(3),
        reason: 'Undo must put the whole selection back, not one row',
      );

      await _settle(tester);
    });
  });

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
