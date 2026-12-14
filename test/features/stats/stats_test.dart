// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Statistics.
//
// Everything is derived from live rows, so the risks are all about
// COUNTING THE WRONG THING: browse results leaking into "your library",
// downloads that are still queued being counted as saved, or a zero
// reading time rendering as "0m" and looking like a broken counter.

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:novel/core/database/database.dart';
import 'package:novel/core/database/database_provider.dart';
import 'package:novel/features/stats/data/stats_providers.dart';
import 'package:novel/features/stats/ui/stats_screen.dart';
import 'package:novel/l10n/app_localizations_delegates.dart';
import 'package:novel/l10n/generated/app_localizations.dart';

void main() {
  late AppDatabase db;

  setUp(() => db = AppDatabase.forTesting(NativeDatabase.memory()));
  tearDown(() => db.close());

  Future<int> addNovel({
    required String title,
    String sourceId = 'src',
    bool inLibrary = true,
    String? status,
  }) => db
      .into(db.novels)
      .insert(
        NovelsCompanion.insert(
          sourceId: sourceId,
          url: '/$title',
          title: title,
          inLibrary: Value(inLibrary),
          status: Value(status),
        ),
      );

  // A monotonic counter, NOT a timestamp: two chapters created in the
  // same microsecond would collide on the (novelId, url) unique key and
  // fail the insert — a flake that shows up roughly one run in three.
  var chapterSeq = 0;
  Future<int> addChapter(int novelId, {bool isRead = false}) => db
      .into(db.chapters)
      .insert(
        ChaptersCompanion.insert(
          novelId: novelId,
          url: '/c${++chapterSeq}',
          name: 'Chapter',
          isRead: Value(isRead),
        ),
      );

  Future<LibraryStats> read() => ProviderContainer(
    overrides: [databaseProvider.overrideWithValue(db)],
  ).read(libraryStatsProvider.future);

  group('counting', () {
    test('a fresh install reports zeroes, not an error', () async {
      expect(await read(), emptyLibraryStats);
    });

    test('novels you merely browsed are not your library', () async {
      // The headline figure is "your library". Counting every novel row
      // would inflate it with everything the user ever tapped on.
      await addNovel(title: 'Mine', inLibrary: true);
      await addNovel(title: 'Just Browsing', inLibrary: false);
      expect((await read()).novels, 1);
    });

    test('distinct sources are counted, not novels', () async {
      await addNovel(title: 'A', sourceId: 'one');
      await addNovel(title: 'B', sourceId: 'one');
      await addNovel(title: 'C', sourceId: 'two');
      expect((await read()).sources, 2);
    });

    test('chapters and read chapters come from library novels only', () async {
      final mine = await addNovel(title: 'Mine');
      final theirs = await addNovel(title: 'Browsed', inLibrary: false);
      await addChapter(mine, isRead: true);
      await addChapter(mine);
      await addChapter(theirs);

      final s = await read();
      expect(s.chapters, 2);
      expect(s.chaptersRead, 1);
    });

    test('only completed downloads count as saved', () async {
      // A queued or failed row is not occupying meaningful space and is
      // not available offline — reporting it as downloaded would be a
      // lie the user notices the moment they go offline.
      final n = await addNovel(title: 'N');
      final a = await addChapter(n);
      final b = await addChapter(n);
      await db
          .into(db.downloads)
          .insert(DownloadsCompanion.insert(chapterId: a, status: 'done'));
      await db
          .into(db.downloads)
          .insert(DownloadsCompanion.insert(chapterId: b, status: 'queued'));
      expect((await read()).downloadedChapters, 1);
    });

    test('finished novels use the shared status vocabulary', () async {
      await addNovel(title: 'Done', status: 'Completed');
      await addNovel(title: 'Going', status: 'Ongoing');
      await addNovel(title: 'Unknown');
      expect((await read()).finishedNovels, 1);
    });

    test('reading time sums across history entries', () async {
      final n = await addNovel(title: 'N');
      final c = await addChapter(n);
      await db
          .into(db.historyEntries)
          .insert(
            HistoryEntriesCompanion.insert(
              chapterId: c,
              readAt: DateTime(2026, 5, 1),
              readingDurationMs: const Value(90 * 60 * 1000),
            ),
          );
      expect((await read()).timeRead, const Duration(minutes: 90));
    });
  });

  group('StatsScreen', () {
    Widget wrap() => ProviderScope(
      overrides: [databaseProvider.overrideWithValue(db)],
      child: MaterialApp(
        localizationsDelegates: kAppLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const StatsScreen(),
      ),
    );

    testWidgets('zero reading time reads as a state, not a broken counter', (
      tester,
    ) async {
      await addNovel(title: 'N');
      await tester.pumpWidget(wrap());
      await tester.pumpAndSettle();

      // "0m" on a fresh install looks like the feature is broken.
      expect(find.text('Not yet'), findsOneWidget);
      expect(find.text('0m'), findsNothing);

      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    });

    testWidgets('renders hours and minutes once there is time to show', (
      tester,
    ) async {
      final n = await addNovel(title: 'N');
      final c = await addChapter(n);
      await db
          .into(db.historyEntries)
          .insert(
            HistoryEntriesCompanion.insert(
              chapterId: c,
              readAt: DateTime(2026, 5, 1),
              readingDurationMs: const Value((2 * 60 + 5) * 60 * 1000),
            ),
          );

      await tester.pumpWidget(wrap());
      await tester.pumpAndSettle();
      expect(find.text('2h 5m'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    });
  });
}
