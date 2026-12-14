// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Phase 4.2 tests — SourceDetailScreen.
//
// Asserts the right widget type renders (the "defined ≠ wired in"
// lesson) and that the cache-aware error UX surfaces correctly:
//   - Happy path: 3 tabs render (Popular/Latest/Filter) with an AppBar
//     search action; NovelCards mount with the fake data.
//   - AppBar search: tapping the search icon swaps the AppBar into a
//     TextField with an empty-state hint until the user submits a query.
//   - First-load failure → inline ErrorState with Retry (no cached data).

import 'package:drift/native.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:novel/core/database/database.dart';
import 'package:novel/core/plugins/plugin_filters_schema.dart';
import 'package:novel/core/database/database_provider.dart';
import 'package:novel/core/plugins/plugin_providers.dart';
import 'package:novel/core/plugins/plugin_service.dart';
import 'package:novel/features/browse/ui/source_detail_screen.dart';
import 'package:novel/l10n/app_localizations_delegates.dart';
import 'package:novel/l10n/generated/app_localizations.dart';
import 'package:novel/widgets/novel_card.dart';

/// Test double for [PluginService]. We `implements` rather than `extends`
/// to avoid the real constructor's `{db, dio}` requirement — only the
/// public scraping methods are exercised by Source Detail.
class _FakePluginService implements PluginService {
  _FakePluginService({this.popular = const [], this.throwError});

  /// Only Popular is exercised by the current Source Detail tests.
  /// Latest + search are reserved for tests that probe those tabs —
  /// add `latest:` / `searchResults:` params back here when needed.
  final List<Map<String, dynamic>> popular;
  final Object? throwError;
  final searches = <String>[];

  @override
  Future<List<Map<String, dynamic>>> getPopular(
    String pluginId,
    int page, {
    Map<String, dynamic>? filters,
  }) async {
    if (throwError != null) throw throwError!;
    return popular;
  }

  @override
  Future<List<Map<String, dynamic>>> getLatest(
    String pluginId,
    int page, {
    Map<String, dynamic>? filters,
  }) async {
    if (throwError != null) throw throwError!;
    return const [];
  }

  @override
  Future<List<Map<String, dynamic>>> search(
    String pluginId,
    String query,
    int page, {
    Map<String, dynamic>? filters,
  }) async {
    searches.add(query);
    if (throwError != null) throw throwError!;
    return const [];
  }

  @override
  Future<Map<String, dynamic>> getNovelDetails(
    String pluginId,
    String novelUrl,
  ) async => throw UnimplementedError();

  @override
  Future<Map<String, dynamic>> getChapter(
    String pluginId,
    String chapterUrl,
  ) async => throw UnimplementedError();

  @override
  void disposePool() {}

  @override
  void dispose() {}

  @override
  Future<List<FilterSchema>> getFilters(String pluginId) async => const [];

  @override
  Future<String?> getBaseUrl(String pluginId) async => null;

  @override
  Future<void> warmUp(String pluginId) async {}
}

Future<AppDatabase> _makeSeededDb({String pluginName = 'Test Source'}) async {
  final db = AppDatabase.forTesting(NativeDatabase.memory());
  await db
      .into(db.plugins)
      .insert(
        PluginsCompanion.insert(
          id: 'test_id',
          name: pluginName,
          language: 'en',
          version: '1.0.0',
          repoUrl: 'https://example.test/repo',
          jsCode: '/* unused in tests */',
        ),
      );
  return db;
}

Widget _wrap({
  required AppDatabase db,
  required PluginService service,
  String pluginId = 'test_id',
  String? initialQuery,
}) {
  return ProviderScope(
    overrides: [
      databaseProvider.overrideWithValue(db),
      pluginServiceProvider.overrideWith((ref) async => service),
    ],
    child: MaterialApp(
      localizationsDelegates: kAppLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: SourceDetailScreen(pluginId: pluginId, initialQuery: initialQuery),
    ),
  );
}

void main() {
  testWidgets(
    'renders Popular/Latest/Filter tabs + AppBar search action; shows novel cards',
    (tester) async {
      final db = await _makeSeededDb();
      addTearDown(db.close);

      final service = _FakePluginService(
        popular: const [
          {
            'url': 'https://example.test/n1',
            'title': 'Novel One',
            'coverUrl': null,
          },
          {
            'url': 'https://example.test/n2',
            'title': 'Novel Two',
            'coverUrl': null,
          },
        ],
      );

      await tester.pumpWidget(_wrap(db: db, service: service));
      await tester.pumpAndSettle();

      // Tabs: Popular / Latest / Filter (Search is no longer a tab).
      expect(find.text('Popular'), findsAtLeast(1));
      expect(find.text('Latest'), findsOneWidget);
      expect(find.text('Filter'), findsOneWidget);
      // AppBar search icon is now the search affordance.
      expect(find.byIcon(Icons.search), findsOneWidget);
      // Plugin name in AppBar title.
      expect(find.text('Test Source'), findsOneWidget);
      // Two novel cards from popular fetch.
      expect(find.byType(NovelCard), findsNWidgets(2));
      expect(find.text('Novel One'), findsOneWidget);
      expect(find.text('Novel Two'), findsOneWidget);
    },
  );

  testWidgets('an initial query opens straight into that search', (
    tester,
  ) async {
    // Global search's source header hands its query over (as in Mihon).
    final db = await _makeSeededDb();
    addTearDown(db.close);
    final service = _FakePluginService();
    await tester.pumpWidget(
      _wrap(db: db, service: service, initialQuery: ' king '),
    );
    await tester.pumpAndSettle();
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.controller!.text, 'king');
    expect(service.searches, ['king']);
    expect(find.text('Latest'), findsNothing, reason: 'tabs hide in search');
  });

  testWidgets(
    'tapping AppBar search icon expands a TextField with empty hint until Enter',
    (tester) async {
      final db = await _makeSeededDb();
      addTearDown(db.close);

      final service = _FakePluginService();

      await tester.pumpWidget(_wrap(db: db, service: service));
      await tester.pumpAndSettle();

      // Initially: no TextField (search isn't expanded yet).
      expect(find.byType(TextField), findsNothing);

      // Tap the AppBar search icon to expand.
      await tester.tap(find.byIcon(Icons.search));
      await tester.pumpAndSettle();

      // AppBar now contains a TextField + close icon. Empty hint shown.
      expect(find.byType(TextField), findsOneWidget);
      expect(find.byIcon(Icons.close), findsOneWidget);
      expect(find.text('Type to search this source.'), findsOneWidget);
    },
  );

  testWidgets(
    'first-load failure renders inline ErrorState with Retry (no cached data)',
    (tester) async {
      final db = await _makeSeededDb();
      addTearDown(db.close);

      final service = _FakePluginService(throwError: Exception('boom'));

      await tester.pumpWidget(_wrap(db: db, service: service));
      await tester.pumpAndSettle();

      expect(find.text("Couldn't load novels."), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
    },
  );

  testWidgets('Filter tab shows the empty state when the source declares '
      'no filters', (tester) async {
    final db = await _makeSeededDb();
    addTearDown(db.close);

    // _FakePluginService.getFilters returns [] → the Filter tab renders
    // the "no filters" empty state rather than the filter sheet button.
    final service = _FakePluginService();

    await tester.pumpWidget(_wrap(db: db, service: service));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Filter'));
    await tester.pumpAndSettle();

    expect(find.text('This source has no filters.'), findsOneWidget);
  });

  // A wide window shows a whole first page without scrolling, and pages
  // used to load only on scroll — the phone report: "only 12 load until
  // the window is narrowed and scrolled".
  testWidgets('a wide window loads the next page without scrolling', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final db = await _makeSeededDb();
    addTearDown(db.close);
    final service = _PagedPluginService(perPage: 12, pages: 2);

    await tester.pumpWidget(_wrap(db: db, service: service));
    await tester.pumpAndSettle();

    expect(service.requested, [1, 2, 3]);
  });
}

/// Hands out [pages] pages of [perPage] distinct novels, then nothing.
class _PagedPluginService extends _FakePluginService {
  _PagedPluginService({required this.perPage, required this.pages});

  final int perPage;
  final int pages;
  final requested = <int>[];

  @override
  Future<List<Map<String, dynamic>>> getPopular(
    String pluginId,
    int page, {
    Map<String, dynamic>? filters,
  }) async {
    requested.add(page);
    if (page > pages) return const [];
    return [
      for (var i = 0; i < perPage; i++)
        {
          'url': 'https://example.test/p$page-$i',
          'title': 'Novel $page-$i',
          'coverUrl': null,
        },
    ];
  }
}
