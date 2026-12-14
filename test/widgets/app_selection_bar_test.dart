// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// The shared selection bars: every action in words, at most four on the
// card with the rest under More, and Select all / Select none on top.
import 'package:flutter/semantics.dart' show SemanticsAction;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:novel/core/theme/app_theme.dart';
import 'package:novel/l10n/app_localizations_delegates.dart';
import 'package:novel/l10n/generated/app_localizations.dart';
import 'package:novel/widgets/app_selection_bar.dart';

void main() {
  Future<void> pump(
    WidgetTester tester, {
    required List<AppSelectionAction> actions,
    bool allSelected = false,
    VoidCallback? onExit,
    VoidCallback? onSelectAll,
    double textScale = 1,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildLightTheme(),
        localizationsDelegates: kAppLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: MediaQuery(
          data: MediaQueryData(
            size: const Size(360, 740),
            textScaler: TextScaler.linear(textScale),
          ),
          child: Scaffold(
            appBar: AppSelectionTopBar(
              count: 3,
              allSelected: allSelected,
              onExit: onExit ?? () {},
              onSelectAll: onSelectAll ?? () {},
              onInvert: () {},
            ),
            bottomNavigationBar: AppSelectionBar(actions: actions),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  List<AppSelectionAction> make(int n, List<String> tapped) => [
    for (var i = 0; i < n; i++)
      AppSelectionAction(
        icon: Icons.circle_outlined,
        label: 'Action $i',
        onPressed: () => tapped.add('Action $i'),
      ),
  ];

  testWidgets('every action shows its words', (tester) async {
    final tapped = <String>[];
    await pump(tester, actions: make(3, tapped));
    for (var i = 0; i < 3; i++) {
      expect(find.text('Action $i'), findsOneWidget);
    }
    await tester.tap(find.text('Action 1'));
    expect(tapped, ['Action 1']);
  });

  testWidgets('five actions: three on the card, the rest under More', (
    tester,
  ) async {
    final tapped = <String>[];
    await pump(tester, actions: make(5, tapped));
    expect(find.text('Action 2'), findsOneWidget);
    expect(find.text('Action 3'), findsNothing);
    await tester.tap(find.text('More'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Action 4'));
    await tester.pumpAndSettle();
    expect(tapped, ['Action 4']);
  });

  testWidgets('top bar: count, Select all; everything picked → Select none', (
    tester,
  ) async {
    var selectAll = 0, exit = 0;
    await pump(
      tester,
      actions: make(2, []),
      onSelectAll: () => selectAll++,
      onExit: () => exit++,
    );
    expect(find.text('3 selected'), findsOneWidget);
    await tester.tap(find.text('Select all'));
    expect(selectAll, 1);

    await pump(
      tester,
      actions: make(2, []),
      allSelected: true,
      onSelectAll: () => selectAll++,
      onExit: () => exit++,
    );
    await tester.tap(find.text('Select none'));
    expect(exit, 1);
  });

  testWidgets('2x text on a small phone: no overflow, targets 48 dp', (
    tester,
  ) async {
    await pump(tester, actions: make(4, []), textScale: 2);
    expect(tester.takeException(), isNull);
    final tile = tester.getSize(
      find.ancestor(of: find.text('Action 0'), matching: find.byType(InkWell)),
    );
    expect(tile.height, greaterThanOrEqualTo(48));
  });

  testWidgets('a screen reader can press an action', (tester) async {
    final semantics = tester.ensureSemantics();
    final tapped = <String>[];
    await pump(tester, actions: make(2, tapped));
    final node = tester.getSemantics(find.text('Action 0'));
    expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
    tester.semantics.tap(find.semantics.byLabel('Action 0'));
    await tester.pump();
    expect(tapped, ['Action 0']);
    semantics.dispose();
  });

  testWidgets('More leaves out disabled actions', (tester) async {
    final tapped = <String>[];
    final actions = [
      ...make(3, tapped),
      const AppSelectionAction(
        icon: Icons.block,
        label: 'Disabled one',
        onPressed: null,
      ),
      AppSelectionAction(
        icon: Icons.circle_outlined,
        label: 'Enabled one',
        onPressed: () => tapped.add('Enabled one'),
      ),
    ];
    await pump(tester, actions: actions);
    await tester.tap(find.text('More'));
    await tester.pumpAndSettle();
    expect(find.text('Disabled one'), findsNothing);
    expect(find.text('Enabled one'), findsOneWidget);
  });
}
