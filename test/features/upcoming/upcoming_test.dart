// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Upcoming — bucketing rules and what the screen refuses to show.
//
// The failure modes worth guarding are both "shows something wrong"
// rather than "crashes": predicting a next chapter for a COMPLETED
// novel, and bucketing by elapsed hours instead of calendar days (so a
// chapter due at 23:00 tonight lands under "Tomorrow").

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:novel/core/database/database.dart';
import 'package:novel/core/database/database_provider.dart';
import 'package:novel/features/upcoming/data/upcoming_providers.dart';
import 'package:novel/features/upcoming/ui/upcoming_screen.dart';
import 'package:novel/l10n/app_localizations_delegates.dart';
import 'package:novel/l10n/generated/app_localizations.dart';

void main() {
  final now = DateTime(2026, 5, 10, 12);

  group('bucketFor', () {
    test('buckets by calendar day, not elapsed hours', () {
      // 23:00 tonight is 11 hours away but still TODAY; 01:00 tomorrow
      // is 13 hours away but is TOMORROW. Bucketing on a Duration would
      // get both backwards.
      expect(bucketFor(DateTime(2026, 5, 10, 23), now), UpcomingBucket.today);
      expect(bucketFor(DateTime(2026, 5, 11, 1), now), UpcomingBucket.tomorrow);
    });

    test('past dates are overdue, not today', () {
      expect(bucketFor(DateTime(2026, 5, 9, 23), now), UpcomingBucket.overdue);
      // Earlier the SAME day still counts as today — the chapter could
      // land any time before midnight.
      expect(bucketFor(DateTime(2026, 5, 10, 1), now), UpcomingBucket.today);
    });

    test('the week boundary is a week out, then later', () {
      expect(bucketFor(DateTime(2026, 5, 17), now), UpcomingBucket.thisWeek);
      expect(bucketFor(DateTime(2026, 5, 18), now), UpcomingBucket.later);
    });
  });

  group('isFinishedStatus', () {
    test('recognises finished states regardless of case and spacing', () {
      for (final s in ['Completed', ' CANCELLED ', 'dropped', 'Licensed']) {
        expect(isFinishedStatus(s), isTrue, reason: s);
      }
    });

    test('ongoing and unknown states are not finished', () {
      for (final s in [null, '', 'Ongoing', 'Hiatus', 'unknown']) {
        expect(isFinishedStatus(s), isFalse, reason: '$s');
      }
    });
  });

  group('groupUpcoming', () {
    test('drops novels with no estimate rather than guessing', () {
      final novels = [
        _novel(id: 1, nextUpdate: DateTime(2026, 5, 10)),
        _novel(id: 2, nextUpdate: null),
      ];
      final grouped = groupUpcoming(novels, now);
      expect(grouped.values.expand((e) => e).map((n) => n.id), [1]);
    });
  });

  group('UpcomingScreen', () {
    testWidgets('hides completed novels — they have no next chapter', (
      tester,
    ) async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      await _insert(db, title: 'Still Running', status: 'Ongoing');
      await _insert(db, title: 'All Done', status: 'Completed');

      await tester.pumpWidget(_wrap(db, now));
      await tester.pumpAndSettle();

      expect(find.text('Still Running'), findsOneWidget);
      expect(find.text('All Done'), findsNothing);

      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    });

    testWidgets('empty library shows guidance, not a blank screen', (
      tester,
    ) async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);

      await tester.pumpWidget(_wrap(db, now));
      await tester.pumpAndSettle();

      expect(find.text('Nothing scheduled yet'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    });

    testWidgets('shows the estimated cadence per novel', (tester) async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      await _insert(db, title: 'Weekly Thing', interval: 7);
      await _insert(db, title: 'Daily Thing', interval: 1);

      await tester.pumpWidget(_wrap(db, now));
      await tester.pumpAndSettle();

      expect(find.text('About every 7 days'), findsOneWidget);
      // Singular is a separate string — "About every 1 days" reads wrong.
      expect(find.text('About every day'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    });
  });
}

Widget _wrap(AppDatabase db, DateTime now) => ProviderScope(
  overrides: [databaseProvider.overrideWithValue(db)],
  child: MaterialApp(
    localizationsDelegates: kAppLocalizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: UpcomingScreen(now: now),
  ),
);

int _seq = 0;

Future<void> _insert(
  AppDatabase db, {
  required String title,
  String status = 'Ongoing',
  int interval = 7,
}) async {
  _seq++;
  await db
      .into(db.novels)
      .insert(
        NovelsCompanion.insert(
          sourceId: 'src',
          url: '/n$_seq',
          title: title,
          status: Value(status),
          inLibrary: const Value(true),
          fetchInterval: Value(interval),
          nextUpdate: Value(DateTime(2026, 5, 12)),
        ),
      );
}

NovelEntity _novel({required int id, DateTime? nextUpdate}) => NovelEntity(
  id: id,
  sourceId: 'src',
  url: '/n$id',
  title: 'Novel $id',
  inLibrary: true,
  unreadCount: 0,
  isManga: false,
  nextUpdate: nextUpdate,
);
