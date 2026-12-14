// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:novel/core/database/database.dart';
import 'package:novel/core/database/database_provider.dart';
import 'package:novel/core/plugins/plugin_providers.dart';
import 'package:novel/core/plugins/plugin_service.dart';
import 'package:novel/core/settings/app_settings_service.dart';
import 'package:novel/features/search/ui/global_search_screen.dart';
import 'package:novel/l10n/app_localizations_delegates.dart';
import 'package:novel/l10n/generated/app_localizations.dart';
import 'package:novel/widgets/novel_card.dart';

/// Search answers per source: a list, an error, or a completer to hold.
class _FakePluginService implements PluginService {
  _FakePluginService(this.answers);

  final Map<String, Object> answers;
  final calls = <String>[];

  @override
  Future<List<Map<String, dynamic>>> search(
    String pluginId,
    String query,
    int page, {
    Map<String, dynamic>? filters,
  }) async {
    calls.add('$pluginId:$query');
    final a = answers[pluginId];
    if (a is Completer<List<Map<String, dynamic>>>) return a.future;
    if (a is Exception) throw a;
    return (a as List<Map<String, dynamic>>?) ?? const [];
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

List<Map<String, dynamic>> _hits(String prefix, int n) => [
  for (var i = 1; i <= n; i++)
    {
      'url': 'https://x.test/$prefix/$i',
      'title': '$prefix $i',
      'coverUrl': null,
    },
];

void main() {
  late AppDatabase db;

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    for (final (id, name, lang) in [
      ('ar1', 'AR One', 'ar'),
      ('ar2', 'AR Two', 'ar'),
      ('en1', 'EN One', 'en'),
    ]) {
      await db
          .into(db.plugins)
          .insert(
            PluginsCompanion.insert(
              id: id,
              name: name,
              language: lang,
              version: '1.0.0',
              repoUrl: 'https://x.test/repo',
              jsCode: '/* unused */',
            ),
          );
    }
  });
  tearDown(() => db.close());

  Future<void> pump(
    WidgetTester tester,
    _FakePluginService service, {
    bool settle = true,
  }) async {
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => const GlobalSearchScreen(initialQuery: 'king'),
        ),
        GoRoute(
          path: '/browse/source/:pluginId',
          builder: (_, s) => Text(
            'source ${s.pathParameters['pluginId']} '
            'q=${s.uri.queryParameters['q']}',
          ),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          pluginServiceProvider.overrideWith((ref) async => service),
        ],
        child: MaterialApp.router(
          localizationsDelegates: kAppLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          routerConfig: router,
        ),
      ),
    );
    if (settle) {
      await tester.pumpAndSettle();
    } else {
      // A source still loading keeps its spinner turning: pump frames.
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
    }
  }

  Future<void> unmount(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
  }

  _FakePluginService mixed() => _FakePluginService({
    'ar1': _hits('ar1', 2),
    'ar2': <Map<String, dynamic>>[],
    'en1': Exception('boom'),
  });

  testWidgets('only a source with results is tall; the others are a line', (
    tester,
  ) async {
    final service = mixed();
    await pump(tester, service);
    expect(find.byType(NovelCard), findsNWidgets(2));
    expect(find.text('No results'), findsOneWidget);
    expect(find.byIcon(Icons.error_outline), findsOneWidget);
    // One results strip; empty and failed sources take no strip height.
    final strips = find.ancestor(
      of: find.byType(NovelCard),
      matching: find.byWidgetPredicate(
        (w) => w is ListView && w.scrollDirection == Axis.horizontal,
      ),
    );
    // (The finder reports one ancestor per card; both share one strip.)
    expect(tester.elementList(strips).toSet(), hasLength(1));
    // Tall enough for a 3:4 cover, not a squeezed one.
    final card = tester.getSize(find.byType(NovelCard).first);
    expect(
      tester.getSize(strips.first).height,
      greaterThan(card.width * 4 / 3),
    );
    // Results first, then the rest in source order.
    final names = [
      for (final n in ['AR One', 'AR Two', 'EN One'])
        tester.getTopLeft(find.text(n)).dy,
    ];
    expect(names, orderedEquals([...names]..sort()));
    // Each source's language under its name.
    expect(find.text('العربية'), findsWidgets);
    await unmount(tester);
  });

  testWidgets('"Has results" keeps only sources that found something, '
      'and is remembered', (tester) async {
    await pump(tester, mixed());
    await tester.tap(find.text('Has results'));
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pumpAndSettle();
    expect(find.text('AR One'), findsOneWidget);
    expect(find.text('AR Two'), findsNothing);
    expect(find.text('EN One'), findsNothing);
    final saved = await tester.runAsync(
      () => AppSettingsService(db).watchGlobalSearchOnlyWithResults().first,
    );
    expect(saved, isTrue);
    await unmount(tester);
  });

  testWidgets('"Has results" with nothing found says so', (tester) async {
    await AppSettingsService(db).setGlobalSearchOnlyWithResults(true);
    await pump(tester, _FakePluginService({}));
    expect(find.text('No source found “king”'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('a language chip narrows the sources and reuses the answers', (
    tester,
  ) async {
    final service = mixed();
    await pump(tester, service);
    expect(service.calls, hasLength(3));

    await tester.tap(find.widgetWithText(ChoiceChip, 'English'));
    await tester.pumpAndSettle();
    expect(find.text('EN One'), findsOneWidget);
    expect(find.text('AR One'), findsNothing);
    expect(find.text('AR Two'), findsNothing);

    await tester.tap(find.widgetWithText(ChoiceChip, 'All languages'));
    await tester.pumpAndSettle();
    expect(find.text('AR One'), findsOneWidget);
    // Every source had already answered this query: nothing asked twice.
    expect(service.calls, hasLength(3));
    await unmount(tester);
  });

  testWidgets('the progress bar counts the sources that answered', (
    tester,
  ) async {
    final slow = Completer<List<Map<String, dynamic>>>();
    final service = _FakePluginService({
      'ar1': _hits('ar1', 1),
      'ar2': slow,
      'en1': <Map<String, dynamic>>[],
    });
    await pump(tester, service, settle: false);
    final bar = tester.widget<LinearProgressIndicator>(
      find.byType(LinearProgressIndicator),
    );
    expect(bar.value, closeTo(2 / 3, 0.001));

    slow.complete(_hits('ar2', 1));
    await tester.pumpAndSettle();
    expect(find.byType(LinearProgressIndicator), findsNothing);
    await unmount(tester);
  });

  testWidgets('a source header opens that source, searching the same query', (
    tester,
  ) async {
    await pump(tester, mixed());
    await tester.tap(find.bySemanticsLabel('Search in AR One'));
    await tester.pumpAndSettle();
    expect(find.text('source ar1 q=king'), findsOneWidget);
    await unmount(tester);
  });
}
