// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// The reader's bottom bar is the main set of reading controls, and every
// button on it is icon-only. Without a label a screen reader announces
// each one as just "button", so each must carry its name — in the
// reader's language.

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:novel/features/reader/ui/reader_bottom_bar.dart';
import 'package:novel/l10n/app_localizations_delegates.dart';
import 'package:novel/l10n/generated/app_localizations.dart';

Widget _bar(
  Locale locale, {
  int currentIndex = 1,
  int total = 3,
  int? progressPercent,
}) => MaterialApp(
  locale: locale,
  localizationsDelegates: kAppLocalizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: Scaffold(
    body: ReaderBottomBar(
      currentIndex: currentIndex,
      total: total,
      progressPercent: progressPercent,
      onPrev: () {},
      onNext: () {},
      onChaptersList: () {},
      onSettings: () {},
    ),
  ),
);

void main() {
  testWidgets('every button is named for a screen reader', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(_bar(const Locale('en')));

    // Flutter's own check: no tappable node without a label or tooltip.
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    for (final name in [
      'Previous chapter',
      'Chapters',
      'Reader settings',
      'Next chapter',
    ]) {
      expect(find.byTooltip(name), findsOneWidget, reason: name);
    }
    semantics.dispose();
  });

  testWidgets('and named in Arabic for an Arabic reader', (tester) async {
    await tester.pumpWidget(_bar(const Locale('ar')));

    expect(find.byTooltip('\u0627\u0644\u0641\u0635\u0644 \u0627\u0644\u0633\u0627\u0628\u0642'), findsOneWidget);
    expect(find.byTooltip('\u0627\u0644\u0641\u0635\u0644 \u0627\u0644\u062A\u0627\u0644\u064A'), findsOneWidget);
  });

  testWidgets('the counter reads chapter-of-total in both languages', (
    tester,
  ) async {
    // The report: in Arabic, chapter 5 of 30 showed as "30 / 5" — the
    // neutral slash let the RTL paragraph swap the numbers.
    await tester.pumpWidget(
      _bar(const Locale('en'), currentIndex: 4, total: 30, progressPercent: 42),
    );
    expect(find.text('5 / 30 · 42%'), findsOneWidget);

    await tester.pumpWidget(
      _bar(const Locale('ar'), currentIndex: 4, total: 30, progressPercent: 42),
    );
    expect(find.text('5 \u0645\u0646 30 · 42%'), findsOneWidget);
  });
}
