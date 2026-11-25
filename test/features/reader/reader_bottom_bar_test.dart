// The reader's bottom bar is the main set of reading controls, and every
// button on it is icon-only. Without a label a screen reader announces
// each one as just "button", so each must carry its name — in the
// reader's language.

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:novel/features/reader/ui/reader_bottom_bar.dart';
import 'package:novel/l10n/app_localizations_delegates.dart';
import 'package:novel/l10n/generated/app_localizations.dart';

Widget _bar(Locale locale) => MaterialApp(
  locale: locale,
  localizationsDelegates: kAppLocalizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: Scaffold(
    body: ReaderBottomBar(
      currentIndex: 1,
      total: 3,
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

    expect(find.byTooltip('الفصل السابق'), findsOneWidget);
    expect(find.byTooltip('الفصل التالي'), findsOneWidget);
  });
}
