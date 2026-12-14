// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// How a list of extensions is sectioned by language.
//
// The previous implementation started a new header whenever the
// language differed from the PREVIOUS row. That is correct only if the
// caller sorted first — an unsorted list produced the same header two,
// three, four times, each over a fragment of that language's rows. It
// happened to look right because the one caller sorted; the Available
// list, which does not, was never grouped at all.

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:novel/widgets/app_panel.dart';
import 'package:novel/widgets/language_grouped_list.dart';

typedef _Row = ({String lang, String name});

List<Widget> group(List<_Row> rows) => languageGroupedChildren<_Row>(
  items: rows,
  languageOf: (r) => r.lang,
  nameOf: (r) => r.name,
  rowBuilder: (r) => Text(r.name),
);

List<String> headersOf(List<Widget> children) => [
  for (final c in children)
    if (c is LanguageHeader) c.language,
];

/// The rows of a group, which sit in its panel (board 5A).
List<String> rowsIn(Widget c) {
  final panel = c is Padding ? c.child : c;
  if (panel is! AppPanel) return const [];
  return [
    for (final r in panel.children)
      if (r is Text) r.data!,
  ];
}

List<String> rowsOf(List<Widget> children) => [
  for (final c in children) ...rowsIn(c),
];

void main() {
  test('an UNSORTED list still gets one header per language', () async {
    final children = group([
      (lang: 'en', name: 'Alpha'),
      (lang: 'ar', name: 'Beta'),
      (lang: 'en', name: 'Gamma'),
      (lang: 'ar', name: 'Delta'),
    ]);
    expect(
      headersOf(children),
      hasLength(2),
      reason: 'a language was split across repeated headers',
    );
    expect(headersOf(children).toSet(), {'en', 'ar'});
  });

  test('rows sit under their own language', () async {
    final children = group([
      (lang: 'en', name: 'Alpha'),
      (lang: 'ar', name: 'Beta'),
      (lang: 'en', name: 'Gamma'),
    ]);
    // Walk the flattened output and check each row follows the right
    // header — the property the whole widget exists to provide.
    String? current;
    final seen = <String, List<String>>{};
    for (final c in children) {
      if (c is LanguageHeader) current = c.language;
      for (final row in rowsIn(c)) {
        seen.putIfAbsent(current!, () => []).add(row);
      }
    }
    expect(seen['en'], ['Alpha', 'Gamma']);
    expect(seen['ar'], ['Beta']);
  });

  test('names are alphabetical inside a language', () async {
    final children = group([
      (lang: 'en', name: 'Zeta'),
      (lang: 'en', name: 'alpha'),
      (lang: 'en', name: 'Mu'),
    ]);
    expect(rowsOf(children), [
      'alpha',
      'Mu',
      'Zeta',
    ], reason: 'a hundred-entry catalogue in arrival order is unnavigable');
  });

  test('languages are ordered by the label the reader sees', () async {
    // Not by the tag: 'ar' sorts before 'en', but العربية sorts after
    // English, and the reader is looking at the label.
    final children = group([(lang: 'ar', name: 'A'), (lang: 'en', name: 'B')]);
    expect(headersOf(children), ['en', 'ar']);
  });

  test('an empty list produces nothing at all', () async {
    expect(group([]), isEmpty);
  });

  test('one language gets one header and no divider', () async {
    final children = group([(lang: 'en', name: 'A'), (lang: 'en', name: 'B')]);
    expect(headersOf(children), ['en']);
    expect(children.whereType<Divider>(), isEmpty);
  });

  test('each language\'s rows sit in one panel, headers carry the prefix', () {
    final children = languageGroupedChildren<({String lang, String name})>(
      items: [(lang: 'en', name: 'A'), (lang: 'en', name: 'B')],
      languageOf: (r) => r.lang,
      nameOf: (r) => r.name,
      rowBuilder: (r) => Text(r.name),
      headerPrefix: 'Installed',
    );
    expect(children.whereType<LanguageHeader>().single.prefix, 'Installed');
    expect(children.whereType<Padding>(), hasLength(1));
    expect(rowsOf(children), ['A', 'B']);
  });
}
