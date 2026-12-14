// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// The app's localization delegates must reach the Material widgets.
//
// Flutter 3.50 moved Material into `material_ui`, with its OWN
// `MaterialLocalizations` type. The delegate list `gen-l10n` still emits
// provides the legacy one, which `material_ui` widgets never read. What
// that breaks depends on the locale, and only one of the two is loud:
//
// * Arabic: no Material strings at all — every AppBar asserts.
// * English: `material_ui`'s built-in English defaults fill in, so the
//   app looks right and nothing fails — which would also hide a list that
//   had lost its Arabic, until an Arabic user opened it.
//
// So this asserts what the user sees, per supported locale.

import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:novel/l10n/app_localizations_delegates.dart';
import 'package:novel/l10n/generated/app_localizations.dart';

Future<BuildContext> _contextIn(WidgetTester tester, Locale locale) async {
  late BuildContext captured;
  await tester.pumpWidget(
    MaterialApp(
      locale: locale,
      localizationsDelegates: kAppLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Builder(
        builder: (context) {
          captured = context;
          return const SizedBox();
        },
      ),
    ),
  );
  await tester.pumpAndSettle();
  return captured;
}

void main() {
  testWidgets('an Arabic app gets Arabic Material and Cupertino strings', (
    tester,
  ) async {
    final context = await _contextIn(tester, const Locale('ar'));

    final material = Localizations.of<MaterialLocalizations>(
      context,
      MaterialLocalizations,
    );
    expect(
      material,
      isNotNull,
      reason:
          'no material_ui MaterialLocalizations for ar: every AppBar asserts',
    );
    expect(
      material!.cancelButtonLabel,
      isNot('Cancel'),
      reason: 'Material fell back to its English defaults in an Arabic app',
    );
    expect(
      Localizations.of<CupertinoLocalizations>(context, CupertinoLocalizations),
      isNotNull,
    );
    expect(Directionality.of(context), TextDirection.rtl);
  });

  testWidgets('every supported locale resolves the Material strings', (
    tester,
  ) async {
    for (final locale in AppLocalizations.supportedLocales) {
      final context = await _contextIn(tester, locale);
      expect(
        Localizations.of<MaterialLocalizations>(context, MaterialLocalizations),
        isNotNull,
        reason: 'no MaterialLocalizations for $locale',
      );
      expect(AppLocalizations.of(context).localeName, locale.languageCode);
    }
  });
}
