// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Day groups for History and Updates: one quiet line per day.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:novel/l10n/app_localizations_delegates.dart';
import 'package:novel/l10n/generated/app_localizations.dart';
import 'package:novel/widgets/date_groups.dart';

void main() {
  group('groupByDay', () {
    test('groups by calendar day and keeps the feed order', () {
      final items = [
        DateTime(2026, 12, 13, 22, 40),
        DateTime(2026, 12, 13, 0, 5),
        DateTime(2026, 12, 12, 23, 59),
        DateTime(2026, 12, 9, 12),
      ];
      final groups = groupByDay(items, (d) => d);
      expect(groups.keys, [
        DateTime(2026, 12, 13),
        DateTime(2026, 12, 12),
        DateTime(2026, 12, 9),
      ]);
      expect(groups[DateTime(2026, 12, 13)], hasLength(2));
    });
  });

  group('dayLabel', () {
    // Sunday 13 Dec 2026, evening.
    final now = DateTime(2026, 12, 13, 20);

    Future<String> label(
      WidgetTester tester,
      DateTime day, {
      Locale locale = const Locale('en'),
    }) async {
      late String out;
      await tester.pumpWidget(
        MaterialApp(
          locale: locale,
          localizationsDelegates: kAppLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) {
              out = dayLabel(context, day, now: now);
              return const SizedBox();
            },
          ),
        ),
      );
      return out;
    }

    testWidgets('today, yesterday, the weekday, then the date', (tester) async {
      expect(await label(tester, DateTime(2026, 12, 13, 1)), 'Today');
      expect(await label(tester, DateTime(2026, 12, 12, 23)), 'Yesterday');
      expect(await label(tester, DateTime(2026, 12, 9)), 'Wednesday');
      expect(await label(tester, DateTime(2026, 12, 7)), 'Monday');
      // A week back is a date, not "Sunday" (that would read as today's).
      expect(await label(tester, DateTime(2026, 12, 6)), 'Dec 6');
      expect(await label(tester, DateTime(2025, 12, 20)), 'Dec 20, 2025');
    });

    testWidgets('a date ahead of the clock reads as today', (tester) async {
      expect(await label(tester, DateTime(2026, 12, 14, 9)), 'Today');
    });

    testWidgets('Arabic names the day in Arabic', (tester) async {
      final ar = await label(
        tester,
        DateTime(2026, 12, 9),
        locale: const Locale('ar'),
      );
      // الأربعاء = Wednesday.
      expect(ar, 'الأربعاء');
    });

    test('counts calendar days across a clock change', () {
      // The day after Egypt left daylight saving is 25 hours long: 24
      // hours back from its first minute lands in the same day.
      final day = DateTime(2026, 10, 29, 23, 30);
      final next = DateTime(2026, 10, 30, 0, 10);
      final groups = groupByDay([next, day], (d) => d);
      expect(groups.keys, [DateTime(2026, 10, 30), DateTime(2026, 10, 29)]);
    });
  });

  testWidgets('the line is a header with no band behind it', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: DateGroupHeader(label: 'Today')),
      ),
    );
    expect(
      tester.getSemantics(find.text('Today')),
      matchesSemantics(label: 'Today', isHeader: true),
    );
    expect(
      find.ancestor(
        of: find.text('Today'),
        matching: find.byWidgetPredicate(
          (w) => w is Container && w.color != null,
        ),
      ),
      findsNothing,
    );
    handle.dispose();
  });
}
