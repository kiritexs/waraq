// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:novel/core/utils/relative_time.dart';
import 'package:novel/l10n/app_localizations_delegates.dart';
import 'package:novel/l10n/generated/app_localizations.dart';

void main() {
  final now = DateTime(2026, 12, 11, 12);

  Future<List<String>> agesIn(WidgetTester tester, Locale locale) async {
    late BuildContext ctx;
    await tester.pumpWidget(
      MaterialApp(
        locale: locale,
        localizationsDelegates: kAppLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (c) {
            ctx = c;
            return const SizedBox();
          },
        ),
      ),
    );
    return [
      for (final d in [
        const Duration(seconds: 20),
        const Duration(minutes: 12),
        const Duration(hours: 3),
        const Duration(days: 2),
      ])
        compactAgo(ctx, now.subtract(d), now: now),
    ];
  }

  testWidgets('English: now, 12m, 3h, 2d', (tester) async {
    expect(await agesIn(tester, const Locale('en')), [
      'now',
      '12m',
      '3h',
      '2d',
    ]);
  });

  testWidgets('Arabic: Arabic units, never "m" / "h" / "d"', (tester) async {
    // The report: History and the repos page read "12m", "3h" in Arabic.
    expect(await agesIn(tester, const Locale('ar')), [
      '\u0627\u0644\u0622\u0646',
      '12 \u062F',
      '3 \u0633',
      '2 \u064A',
    ]);
  });

  testWidgets('a week or more is a date, not "9d"', (tester) async {
    late BuildContext ctx;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: kAppLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (c) {
            ctx = c;
            return const SizedBox();
          },
        ),
      ),
    );
    final when = now.subtract(const Duration(days: 9));
    expect(compactAgo(ctx, when, now: now), 'Dec 2');
    expect(compactAgo(ctx, when, now: now, withYear: true), 'Dec 2, 2026');
  });
}
