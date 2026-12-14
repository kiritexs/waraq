// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Phase 4.3 tests — NovelDetailsScreen.
//
// Asserts:
//   - Happy path: novel header (author, status, genres) + chapter list
//     render from the fake plugin's getNovelDetails response.
//   - Add-to-library toggle flips visible state AND persists to DB.
//   - First-load failure → inline ErrorState with Retry (no cached data).
//   - Tapping a chapter row shows the Phase 3 placeholder SnackBar.

import 'dart:io';
import 'dart:math' as math;

import 'package:drift/drift.dart' show OrderingTerm, Value;
import 'package:drift/native.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:novel/core/theme/app_theme.dart';
import 'package:novel/core/database/database.dart';
import 'package:novel/core/database/database_provider.dart';
import 'package:novel/core/plugins/plugin_filters_schema.dart';
import 'package:novel/core/plugins/plugin_providers.dart';
import 'package:novel/core/plugins/plugin_service.dart';
import 'package:novel/features/downloads/data/download_service.dart';
import 'package:novel/features/novel_details/data/novel_details_notifier.dart';
import 'package:novel/features/novel_details/ui/novel_details_screen.dart';
import 'package:novel/l10n/app_localizations_delegates.dart';
import 'package:novel/widgets/app_selection_bar.dart';
import 'package:novel/l10n/generated/app_localizations.dart';
import 'package:novel/features/downloads/data/local_chapter_store.dart';

class _FakePluginService implements PluginService {
  _FakePluginService({this.details, this.throwError, this.chapter});

  final Map<String, dynamic>? details;
  final Object? throwError;

  /// Optional canned response for `getChapter` — used by tests that
  /// touch the download worker. Default throws UnimplementedError so
  /// unexpected calls still fail loudly.
  final Map<String, dynamic>? chapter;

  @override
  Future<Map<String, dynamic>> getNovelDetails(
    String pluginId,
    String novelUrl,
  ) async {
    if (throwError != null) throw throwError!;
    return details ?? const <String, dynamic>{};
  }

  // Unused by Novel Details — stubs that throw if hit unexpectedly.
  @override
  Future<List<Map<String, dynamic>>> getPopular(
    String pluginId,
    int page, {
    Map<String, dynamic>? filters,
  }) async => throw UnimplementedError();

  @override
  Future<List<Map<String, dynamic>>> getLatest(
    String pluginId,
    int page, {
    Map<String, dynamic>? filters,
  }) async => throw UnimplementedError();

  @override
  Future<List<Map<String, dynamic>>> search(
    String pluginId,
    String query,
    int page, {
    Map<String, dynamic>? filters,
  }) async => throw UnimplementedError();

  @override
  Future<Map<String, dynamic>> getChapter(
    String pluginId,
    String chapterUrl,
  ) async {
    if (chapter == null) throw UnimplementedError();
    return chapter!;
  }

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

/// Returns the smallest chapter id in the DB — used by swipe tests
/// that need the `Dismissible` key. The chapter list is upserted by the
/// notifier on screen build, so ids aren't predictable from outside.
Future<int> _firstChapterId(AppDatabase db) async {
  final rows =
      await (db.select(db.chapters)
            ..orderBy([(t) => OrderingTerm.asc(t.id)])
            ..limit(1))
          .get();
  return rows.first.id;
}

Future<({AppDatabase db, int novelId})> _makeSeeded({
  String title = 'Test Novel',
}) async {
  final db = AppDatabase.forTesting(NativeDatabase.memory());
  final id = await db
      .into(db.novels)
      .insert(
        NovelsCompanion.insert(
          sourceId: 'test_plugin',
          url: 'https://example.test/novel/abc',
          title: title,
        ),
      );
  return (db: db, novelId: id);
}

Widget _wrap({
  required AppDatabase db,
  required PluginService service,
  required int novelId,
  Directory? downloadDir,
}) {
  // Only the download test injects a real DownloadService with a temp
  // directory — every other test leaves the provider in its default
  // (FutureProvider that calls getApplicationDocumentsDirectory). That
  // future never resolves in widget tests, but since most tests don't
  // touch the download UI it just stays pending without side-effects.
  // Overriding it for every test caused the worker's pending Future
  // to bleed across tests and trip the framework's "!inTest" assertion.
  final overrides = <Override>[
    databaseProvider.overrideWithValue(db),
    pluginServiceProvider.overrideWith((ref) async => service),
    if (downloadDir != null)
      downloadServiceProvider.overrideWith(
        (ref) async => DownloadService(
          db: db,
          plugins: () async => service,
          storeProvider: () async => LocalChapterStore(downloadDir),
        ),
      ),
  ];
  return ProviderScope(
    overrides: overrides,
    child: MaterialApp(
      localizationsDelegates: kAppLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: NovelDetailsScreen(novelId: novelId),
    ),
  );
}

/// WCAG contrast ratio between two opaque colours.
double _contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

void main() {
  testWidgets('renders novel header + genres + chapter list', (tester) async {
    final seeded = await _makeSeeded();
    addTearDown(seeded.db.close);

    final service = _FakePluginService(
      details: const {
        'title': 'Test Novel Full',
        'author': 'Test Author',
        'description': 'A description of the test novel.',
        'coverUrl': null,
        'status': 'ongoing',
        'genres': ['Fantasy', 'Adventure'],
        'chapters': [
          {
            'url': 'https://example.test/ch1',
            'name': 'Chapter 1',
            'chapterNumber': 1,
            'dateUpload': null,
          },
          {
            'url': 'https://example.test/ch2',
            'name': 'Chapter 2',
            'chapterNumber': 2,
            'dateUpload': null,
          },
        ],
      },
    );

    await tester.pumpWidget(
      _wrap(db: seeded.db, service: service, novelId: seeded.novelId),
    );
    await tester.pumpAndSettle();

    expect(find.text('Test Author'), findsOneWidget);
    expect(find.text('Ongoing'), findsOneWidget);
    expect(find.text('Fantasy'), findsOneWidget);
    expect(find.text('Adventure'), findsOneWidget);
    expect(find.text('Chapter 1'), findsOneWidget);
    expect(find.text('Chapter 2'), findsOneWidget);
    expect(find.text('Add to library'), findsOneWidget);
  });

  // A read chapter's title was drawn in `outline`, the hairline BORDER
  // colour: 1.22:1 in light and 1.38:1 in dark, so a finished chapter
  // all but disappeared. Measured in the app's real themes. Built for iOS,
  // whose type scale uses the system font rather than google_fonts, so
  // nothing reaches for the network.
  for (final (name, theme) in [
    ('light', buildLightTheme(platform: TargetPlatform.iOS)),
    ('dark', buildDarkTheme(platform: TargetPlatform.iOS)),
  ]) {
    testWidgets('a read chapter title stays legible ($name)', (tester) async {
      final seeded = await _makeSeeded();
      addTearDown(seeded.db.close);
      await seeded.db
          .into(seeded.db.chapters)
          .insert(
            ChaptersCompanion.insert(
              novelId: seeded.novelId,
              url: 'https://example.test/ch1',
              name: 'Chapter 1',
              isRead: const Value(true),
            ),
          );
      final service = _FakePluginService(
        details: const {
          'title': 'Test',
          'status': 'unknown',
          'genres': <String>[],
          'chapters': [
            {'url': 'https://example.test/ch1', 'name': 'Chapter 1'},
          ],
        },
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            databaseProvider.overrideWithValue(seeded.db),
            pluginServiceProvider.overrideWith((ref) async => service),
          ],
          child: MaterialApp(
            theme: theme,
            localizationsDelegates: kAppLocalizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: NovelDetailsScreen(novelId: seeded.novelId),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Read: greyed, with the read mark, and no strike-through (it read
      // as "deleted" and ran through Arabic letters).
      final title = tester.widget<Text>(
        find.byWidgetPredicate(
          (w) =>
              w is Text &&
              w.textSpan?.toPlainText().contains('Chapter 1') == true,
        ),
      );
      expect(title.style?.decoration, isNot(TextDecoration.lineThrough));
      expect(find.byIcon(Icons.done_all_rounded), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('Read')), findsWidgets);
      final ratio = _contrast(
        title.style!.color!,
        theme.scaffoldBackgroundColor,
      );
      expect(
        ratio,
        greaterThanOrEqualTo(4.5),
        reason:
            'WCAG AA needs 4.5:1 for body text; got ${ratio.toStringAsFixed(2)}',
      );
    });
  }

  group('wide window', () {
    Future<void> pumpAt(WidgetTester tester, Size size) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final seeded = await _makeSeeded();
      addTearDown(seeded.db.close);
      final service = _FakePluginService(
        details: const {
          'title': 'Test',
          'status': 'unknown',
          'genres': <String>[],
          'chapters': [
            {'url': 'https://example.test/ch1', 'name': 'Chapter 1'},
            {'url': 'https://example.test/ch2', 'name': 'Chapter 2'},
          ],
        },
      );
      await tester.pumpWidget(
        _wrap(db: seeded.db, service: service, novelId: seeded.novelId),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('the novel beside its chapters, each scrolling on its own', (
      tester,
    ) async {
      await pumpAt(tester, const Size(1280, 800));
      final header = tester.getRect(find.text('Add to library'));
      final chapter = tester.getRect(find.text('Chapter 1'));
      expect(
        chapter.left,
        greaterThan(header.right),
        reason: 'chapters sit beside the header, not under it',
      );
      expect(find.byType(VerticalDivider), findsOneWidget);
      expect(find.byType(CustomScrollView), findsNWidgets(2));
    });

    testWidgets('a landscape phone stays one column', (tester) async {
      await pumpAt(tester, const Size(900, 420));
      expect(find.byType(VerticalDivider), findsNothing);
      expect(find.byType(CustomScrollView), findsOneWidget);
    });
  });

  group('adding a novel already in the library under the same name', () {
    // The other copy: same story, an older address, chapter 1 read.
    Future<({AppDatabase db, int novelId, int otherId})> seedPair() async {
      final seeded = await _makeSeeded(title: 'An Extra\u2019s POV');
      final db = seeded.db;
      final otherId = await db
          .into(db.novels)
          .insert(
            NovelsCompanion.insert(
              sourceId: 'test_plugin',
              url: 'https://example.test/series/old',
              // Saved with the entity a source once left undecoded.
              title: 'An Extra&#8217;s POV',
              inLibrary: const Value(true),
            ),
          );
      await db
          .into(db.chapters)
          .insert(
            ChaptersCompanion.insert(
              novelId: otherId,
              url: 'https://example.test/old/1',
              name: 'Chapter 1',
              chapterNumber: const Value(1),
              isRead: const Value(true),
            ),
          );
      return (db: db, novelId: seeded.novelId, otherId: otherId);
    }

    _FakePluginService service() => _FakePluginService(
      details: const {
        'title': 'An Extra\u2019s POV',
        'status': 'unknown',
        'genres': <String>[],
        'chapters': [
          {
            'url': 'https://example.test/ch1',
            'name': 'Chapter 1',
            'chapterNumber': 1,
          },
        ],
      },
    );

    Future<NovelEntity> row(AppDatabase db, int id) =>
        (db.select(db.novels)..where((t) => t.id.equals(id))).getSingle();

    testWidgets('asks first; Copy keeps both and copies the progress', (
      tester,
    ) async {
      final pair = await seedPair();
      addTearDown(pair.db.close);
      await tester.pumpWidget(
        _wrap(db: pair.db, service: service(), novelId: pair.novelId),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Add to library'));
      await tester.pumpAndSettle();
      expect(find.text('Already in your library'), findsOneWidget);
      await tester.tap(find.text('Copy progress, keep both'));
      await tester.pumpAndSettle();

      expect((await row(pair.db, pair.novelId)).inLibrary, isTrue);
      expect((await row(pair.db, pair.otherId)).inLibrary, isTrue);
      final chapter = await (pair.db.select(
        pair.db.chapters,
      )..where((t) => t.novelId.equals(pair.novelId))).getSingle();
      expect(chapter.isRead, isTrue, reason: 'progress copied by number');
    });

    testWidgets('Move retires the other copy', (tester) async {
      final pair = await seedPair();
      addTearDown(pair.db.close);
      await tester.pumpWidget(
        _wrap(db: pair.db, service: service(), novelId: pair.novelId),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add to library'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Move progress here'));
      await tester.pumpAndSettle();

      expect((await row(pair.db, pair.novelId)).inLibrary, isTrue);
      expect((await row(pair.db, pair.otherId)).inLibrary, isFalse);
    });

    testWidgets('Add anyway leaves the other copy alone', (tester) async {
      final pair = await seedPair();
      addTearDown(pair.db.close);
      await tester.pumpWidget(
        _wrap(db: pair.db, service: service(), novelId: pair.novelId),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add to library'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add anyway'));
      await tester.pumpAndSettle();

      expect((await row(pair.db, pair.novelId)).inLibrary, isTrue);
      final chapter = await (pair.db.select(
        pair.db.chapters,
      )..where((t) => t.novelId.equals(pair.novelId))).getSingle();
      expect(chapter.isRead, isFalse);
    });

    testWidgets('no same-named novel: adds straight away', (tester) async {
      final seeded = await _makeSeeded(title: 'Unique');
      addTearDown(seeded.db.close);
      await tester.pumpWidget(
        _wrap(db: seeded.db, service: service(), novelId: seeded.novelId),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add to library'));
      await tester.pumpAndSettle();
      expect(find.text('Already in your library'), findsNothing);
      expect((await row(seeded.db, seeded.novelId)).inLibrary, isTrue);
    });
  });

  testWidgets('opening a novel replaces a stale saved title', (tester) async {
    // First saved while the plugin mis-decoded it; the source now sends
    // the right title, and the screen must follow it.
    final seeded = await _makeSeeded(title: 'An Extra&#8217;s POV');
    addTearDown(seeded.db.close);
    final service = _FakePluginService(
      details: const {
        'title': 'An Extra\u2019s POV',
        'status': 'unknown',
        'genres': <String>[],
        'chapters': <Map<String, dynamic>>[],
      },
    );
    await tester.pumpWidget(
      _wrap(db: seeded.db, service: service, novelId: seeded.novelId),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('&#8217;'), findsNothing);
    expect(find.text('An Extra\u2019s POV'), findsWidgets);
    final row = await (seeded.db.select(
      seeded.db.novels,
    )..where((t) => t.id.equals(seeded.novelId))).getSingle();
    expect(row.title, 'An Extra\u2019s POV');
  });

  testWidgets('Add to library toggle flips visible state and persists to DB', (
    tester,
  ) async {
    final seeded = await _makeSeeded();
    addTearDown(seeded.db.close);

    final service = _FakePluginService(
      details: const {
        'title': 'Test',
        'author': null,
        'description': null,
        'status': 'unknown',
        'genres': <String>[],
        'chapters': <Map<String, dynamic>>[],
      },
    );

    await tester.pumpWidget(
      _wrap(db: seeded.db, service: service, novelId: seeded.novelId),
    );
    await tester.pumpAndSettle();

    expect(find.text('Add to library'), findsOneWidget);
    expect(find.text('In library'), findsNothing);

    await tester.tap(find.text('Add to library'));
    await tester.pumpAndSettle();

    expect(find.text('In library'), findsOneWidget);
    expect(find.text('Add to library'), findsNothing);

    final novel = await (seeded.db.select(
      seeded.db.novels,
    )..where((t) => t.id.equals(seeded.novelId))).getSingle();
    expect(novel.inLibrary, isTrue);
  });

  testWidgets(
    'first-load failure renders inline ErrorState with Retry (no cached data)',
    (tester) async {
      final seeded = await _makeSeeded();
      addTearDown(seeded.db.close);

      final service = _FakePluginService(throwError: Exception('network down'));

      await tester.pumpWidget(
        _wrap(db: seeded.db, service: service, novelId: seeded.novelId),
      );
      await tester.pumpAndSettle();

      expect(find.text("Couldn't load this novel."), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
    },
  );

  testWidgets(
    'refreshing the screen upserts chapters without UNIQUE constraint conflict',
    (tester) async {
      // Regression for the SqliteException(2067) caught in the live app:
      // Drift's `insertOnConflictUpdate` targets the PK by default, which
      // doesn't catch the `(novel_id, url)` unique key conflict on the
      // second persist. The fix uses `insert(..., onConflict: DoUpdate(
      // target: [novelId, url]))` to target the right key.
      final seeded = await _makeSeeded();
      addTearDown(seeded.db.close);

      final service = _FakePluginService(
        details: const {
          'title': 'Test',
          'status': 'unknown',
          'genres': <String>[],
          'chapters': [
            {
              'url': 'https://example.test/ch1',
              'name': 'Chapter 1',
              'chapterNumber': 1,
              'dateUpload': null,
            },
            {
              'url': 'https://example.test/ch2',
              'name': 'Chapter 2',
              'chapterNumber': 2,
              'dateUpload': null,
            },
          ],
        },
      );

      late ProviderContainer container;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            databaseProvider.overrideWithValue(seeded.db),
            pluginServiceProvider.overrideWith((ref) async => service),
          ],
          child: Consumer(
            builder: (ctx, ref, _) {
              container = ProviderScope.containerOf(ctx);
              return MaterialApp(
                localizationsDelegates: kAppLocalizationsDelegates,
                supportedLocales: AppLocalizations.supportedLocales,
                home: NovelDetailsScreen(novelId: seeded.novelId),
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      // First persist completed — assert two chapter rows exist.
      var chapters = await seeded.db.select(seeded.db.chapters).get();
      expect(chapters.length, 2);

      // Mark Chapter 1 as read manually so we can verify the upsert
      // preserves user state.
      await (seeded.db.update(seeded.db.chapters)
            ..where((t) => t.url.equals('https://example.test/ch1')))
          .write(const ChaptersCompanion(isRead: Value(true)));

      // Trigger refresh — runs `build` again, which re-persists.
      await container
          .read(novelDetailsProvider(seeded.novelId).notifier)
          .refresh();
      await tester.pumpAndSettle();

      // No exception surfaced, chapter count unchanged, isRead preserved.
      expect(tester.takeException(), isNull);
      chapters = await seeded.db.select(seeded.db.chapters).get();
      expect(chapters.length, 2);
      final chapter1 = chapters.firstWhere(
        (c) => c.url == 'https://example.test/ch1',
      );
      expect(chapter1.isRead, isTrue);
    },
  );

  // Note: the Phase 3 placeholder SnackBar test was removed when chapter
  // taps started pushing `/reader/:chapterId` instead. Navigation is
  // exercised by the live app + the end-to-end integration test that
  // lands in Phase 6.5.

  testWidgets(
    'long-press enters selection mode; tapping mark-as-read flips isRead and exits',
    (tester) async {
      final seeded = await _makeSeeded();
      addTearDown(seeded.db.close);

      final service = _FakePluginService(
        details: const {
          'title': 'Test',
          'status': 'unknown',
          'genres': <String>[],
          'chapters': [
            {
              'url': 'https://example.test/ch1',
              'name': 'Chapter 1',
              'chapterNumber': 1,
              'dateUpload': null,
            },
          ],
        },
      );

      await tester.pumpWidget(
        _wrap(db: seeded.db, service: service, novelId: seeded.novelId),
      );
      await tester.pumpAndSettle();

      // Long-press → selection-mode AppBar.
      await tester.longPress(find.text('Chapter 1'));
      await tester.pumpAndSettle();
      expect(find.text('1 selected'), findsOneWidget);
      expect(find.byIcon(Icons.close), findsOneWidget);
      expect(find.byIcon(Icons.check_circle_outline), findsOneWidget);

      await tester.tap(find.byIcon(Icons.check_circle_outline));
      await tester.pumpAndSettle();

      final chapter = await (seeded.db.select(
        seeded.db.chapters,
      )..where((t) => t.url.equals('https://example.test/ch1'))).getSingle();
      expect(chapter.isRead, isTrue);
      expect(chapter.lastReadAt, isNotNull);
      // Selection exits after applying the action.
      expect(find.text('1 selected'), findsNothing);
    },
  );

  testWidgets(
    'bookmark icon flips between add and remove based on the selection state',
    (tester) async {
      final seeded = await _makeSeeded();
      addTearDown(seeded.db.close);

      final service = _FakePluginService(
        details: const {
          'title': 'Test',
          'status': 'unknown',
          'genres': <String>[],
          'chapters': [
            {
              'url': 'https://example.test/ch1',
              'name': 'Chapter 1',
              'chapterNumber': 1,
              'dateUpload': null,
            },
          ],
        },
      );

      await tester.pumpWidget(
        _wrap(db: seeded.db, service: service, novelId: seeded.novelId),
      );
      await tester.pumpAndSettle();

      await tester.longPress(find.text('Chapter 1'));
      await tester.pumpAndSettle();

      // Scope to the selection bar — the header's "Add to library" button
      // also uses `bookmark_add_outlined`, and the swipe-reveal does too
      // (when present), so unscoped `find.byIcon` matches multiple.
      final addInBar = find.descendant(
        of: find.byType(AppSelectionBar),
        matching: find.byIcon(Icons.bookmark_add_outlined),
      );
      final removeInBar = find.descendant(
        of: find.byType(AppSelectionBar),
        matching: find.byIcon(Icons.bookmark_remove_outlined),
      );

      // Unbookmarked chapter selected → the selection bar shows the "add" icon.
      expect(addInBar, findsOneWidget);
      expect(removeInBar, findsNothing);

      await tester.tap(addInBar);
      await tester.pumpAndSettle();

      final chapter = await (seeded.db.select(
        seeded.db.chapters,
      )..where((t) => t.url.equals('https://example.test/ch1'))).getSingle();
      expect(chapter.isBookmarked, isTrue);

      // Re-enter selection — the bookmarked chapter flips the icon.
      await tester.longPress(find.text('Chapter 1'));
      await tester.pumpAndSettle();
      expect(removeInBar, findsOneWidget);
      expect(addInBar, findsNothing);
    },
  );

  testWidgets(
    '"Mark previous as read" (single-selection overflow) marks earlier chapters',
    (tester) async {
      final seeded = await _makeSeeded();
      addTearDown(seeded.db.close);

      final service = _FakePluginService(
        details: const {
          'title': 'Test',
          'status': 'unknown',
          'genres': <String>[],
          'chapters': [
            {
              'url': 'https://example.test/ch1',
              'name': 'Chapter 1',
              'chapterNumber': 1,
              'dateUpload': null,
            },
            {
              'url': 'https://example.test/ch2',
              'name': 'Chapter 2',
              'chapterNumber': 2,
              'dateUpload': null,
            },
            {
              'url': 'https://example.test/ch3',
              'name': 'Chapter 3',
              'chapterNumber': 3,
              'dateUpload': null,
            },
          ],
        },
      );

      await tester.pumpWidget(
        _wrap(db: seeded.db, service: service, novelId: seeded.novelId),
      );
      await tester.pumpAndSettle();

      await tester.longPress(find.text('Chapter 3'));
      await tester.pumpAndSettle();
      // Mark-previous is the fifth chapter action, so it sits under More
      // on the selection bar.
      await tester.tap(find.text('More'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mark previous as read'));
      await tester.pumpAndSettle();

      final chapters = await (seeded.db.select(
        seeded.db.chapters,
      )..orderBy([(t) => OrderingTerm.asc(t.sourceOrder)])).get();
      expect(chapters[0].isRead, isTrue); // Chapter 1
      expect(chapters[1].isRead, isTrue); // Chapter 2
      expect(chapters[2].isRead, isFalse); // Chapter 3 — pivot, unchanged
    },
  );

  testWidgets(
    'tap a second chapter while in selection mode adds it; bulk mark-as-read flips both',
    (tester) async {
      final seeded = await _makeSeeded();
      addTearDown(seeded.db.close);

      final service = _FakePluginService(
        details: const {
          'title': 'Test',
          'status': 'unknown',
          'genres': <String>[],
          'chapters': [
            {
              'url': 'https://example.test/ch1',
              'name': 'Chapter 1',
              'chapterNumber': 1,
              'dateUpload': null,
            },
            {
              'url': 'https://example.test/ch2',
              'name': 'Chapter 2',
              'chapterNumber': 2,
              'dateUpload': null,
            },
          ],
        },
      );

      await tester.pumpWidget(
        _wrap(db: seeded.db, service: service, novelId: seeded.novelId),
      );
      await tester.pumpAndSettle();

      await tester.longPress(find.text('Chapter 1'));
      await tester.pumpAndSettle();
      expect(find.text('1 selected'), findsOneWidget);

      // Tap on Chapter 2 — joins the selection (no Reader push because
      // we're already in selection mode).
      await tester.tap(find.text('Chapter 2'));
      await tester.pumpAndSettle();
      expect(find.text('2 selected'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.check_circle_outline));
      await tester.pumpAndSettle();

      final chapters = await seeded.db.select(seeded.db.chapters).get();
      expect(chapters.every((c) => c.isRead), isTrue);
    },
  );

  testWidgets(
    'partial-progress bar appears when 0 < scrollPosition < 0.95 and isRead == false',
    (tester) async {
      final seeded = await _makeSeeded();
      addTearDown(seeded.db.close);

      final service = _FakePluginService(
        details: const {
          'title': 'Test',
          'status': 'unknown',
          'genres': <String>[],
          'chapters': [
            {
              'url': 'https://example.test/ch1',
              'name': 'Chapter 1',
              'chapterNumber': 1,
              'dateUpload': null,
            },
          ],
        },
      );

      await tester.pumpWidget(
        _wrap(db: seeded.db, service: service, novelId: seeded.novelId),
      );
      await tester.pumpAndSettle();

      expect(find.byType(LinearProgressIndicator), findsNothing);

      // Bump scrollPosition to 0.5 directly in DB.
      await (seeded.db.update(seeded.db.chapters)
            ..where((t) => t.url.equals('https://example.test/ch1')))
          .write(const ChaptersCompanion(scrollPosition: Value(0.5)));

      // Force a re-read by going through the selection → bookmark
      // cycle. Scope the bookmark icon find to the selection bar so it
      // doesn't fight the header's "Add to library" button.
      await tester.longPress(find.text('Chapter 1'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(AppSelectionBar),
          matching: find.byIcon(Icons.bookmark_add_outlined),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(LinearProgressIndicator), findsOneWidget);

      // Mark as read → progress bar disappears (only shown when !isRead).
      await tester.longPress(find.text('Chapter 1'));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.check_circle_outline));
      await tester.pumpAndSettle();
      expect(find.byType(LinearProgressIndicator), findsNothing);
    },
  );

  testWidgets(
    'the selection bar\'s Download enqueues a downloads row for the selection',
    (tester) async {
      final seeded = await _makeSeeded();
      addTearDown(seeded.db.close);

      // PluginService.getChapter is invoked by the download worker
      // immediately after enqueue. Return a small fake body so the
      // worker reaches `done` instead of `failed`.
      final service = _FakePluginService(
        details: const {
          'title': 'Test',
          'status': 'unknown',
          'genres': <String>[],
          'chapters': [
            {
              'url': 'https://example.test/ch1',
              'name': 'Chapter 1',
              'chapterNumber': 1,
              'dateUpload': null,
            },
          ],
        },
        chapter: const {
          'paragraphs': ['Hello world'],
        },
      );

      final tmp = Directory.systemTemp.createTempSync('novel_dl_test_');
      addTearDown(() {
        // Best-effort cleanup. The assertion below doesn't wait for the
        // download worker to finish, so on Windows it may still hold the
        // just-written `<id>.txt` handle when this runs — a recursive
        // delete then throws PathAccessException (errno 32, file in use).
        // A leaked temp dir under systemTemp is harmless (the OS reclaims
        // it), so swallow the lock error rather than fail the test on it.
        try {
          if (tmp.existsSync()) tmp.deleteSync(recursive: true);
        } catch (_) {}
      });
      await tester.pumpWidget(
        _wrap(
          db: seeded.db,
          service: service,
          novelId: seeded.novelId,
          downloadDir: tmp,
        ),
      );
      await tester.pumpAndSettle();

      // Open selection mode then tap Download on the selection bar.
      await tester.longPress(find.text('Chapter 1'));
      await tester.pumpAndSettle();
      // Two download icons exist (per-row + selection bar). The selection bar
      // is the descendant we want — scope the lookup.
      final bottomDownload = find.descendant(
        of: find.byType(AppSelectionBar),
        matching: find.byIcon(Icons.download_outlined),
      );
      await tester.tap(bottomDownload);
      // NOT pumpAndSettle: the worker flips the row to `downloading`, which
      // renders an indeterminate CircularProgressIndicator — an animation
      // that never lets pumpAndSettle settle (it times out). We only need
      // the enqueue's DB write to commit; bounded pumps process the tap,
      // land the `downloads` row, and give the worker a moment to start.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      // A `downloads` row exists for the selected chapter. Worker may
      // already have flipped it to `done`; either `queued` /
      // `downloading` / `done` is acceptable — we just want proof the
      // enqueue happened.
      final rows = await seeded.db.select(seeded.db.downloads).get();
      expect(rows, hasLength(1));
      expect(rows.first.status, anyOf('queued', 'downloading', 'done'));
    },
  );

  testWidgets('swipe right (start→end) on a chapter row toggles isRead', (
    tester,
  ) async {
    final seeded = await _makeSeeded();
    addTearDown(seeded.db.close);

    final service = _FakePluginService(
      details: const {
        'title': 'Test',
        'status': 'unknown',
        'genres': <String>[],
        'chapters': [
          {
            'url': 'https://example.test/ch1',
            'name': 'Chapter 1',
            'chapterNumber': 1,
            'dateUpload': null,
          },
        ],
      },
    );

    await tester.pumpWidget(
      _wrap(db: seeded.db, service: service, novelId: seeded.novelId),
    );
    await tester.pumpAndSettle();

    // Find the Dismissible by its key (chapter-row-<id>).
    final row = find.byKey(
      ValueKey('chapter-row-${await _firstChapterId(seeded.db)}'),
    );
    expect(row, findsOneWidget);

    // Fling right past the dismiss threshold.
    await tester.fling(row, const Offset(500, 0), 1000);
    await tester.pumpAndSettle();

    final chapter = await (seeded.db.select(
      seeded.db.chapters,
    )..where((t) => t.url.equals('https://example.test/ch1'))).getSingle();
    expect(chapter.isRead, isTrue);
  });

  testWidgets('swipe left (end→start) on a chapter row toggles isBookmarked', (
    tester,
  ) async {
    final seeded = await _makeSeeded();
    addTearDown(seeded.db.close);

    final service = _FakePluginService(
      details: const {
        'title': 'Test',
        'status': 'unknown',
        'genres': <String>[],
        'chapters': [
          {
            'url': 'https://example.test/ch1',
            'name': 'Chapter 1',
            'chapterNumber': 1,
            'dateUpload': null,
          },
        ],
      },
    );

    await tester.pumpWidget(
      _wrap(db: seeded.db, service: service, novelId: seeded.novelId),
    );
    await tester.pumpAndSettle();

    final row = find.byKey(
      ValueKey('chapter-row-${await _firstChapterId(seeded.db)}'),
    );
    await tester.fling(row, const Offset(-500, 0), 1000);
    await tester.pumpAndSettle();

    final chapter = await (seeded.db.select(
      seeded.db.chapters,
    )..where((t) => t.url.equals('https://example.test/ch1'))).getSingle();
    expect(chapter.isBookmarked, isTrue);
  });

  testWidgets(
    'swipe is disabled in selection mode (Dismissible absent from chapter rows)',
    (tester) async {
      final seeded = await _makeSeeded();
      addTearDown(seeded.db.close);

      final service = _FakePluginService(
        details: const {
          'title': 'Test',
          'status': 'unknown',
          'genres': <String>[],
          'chapters': [
            {
              'url': 'https://example.test/ch1',
              'name': 'Chapter 1',
              'chapterNumber': 1,
              'dateUpload': null,
            },
          ],
        },
      );

      await tester.pumpWidget(
        _wrap(db: seeded.db, service: service, novelId: seeded.novelId),
      );
      await tester.pumpAndSettle();

      // Dismissible present outside selection mode.
      expect(find.byType(Dismissible), findsOneWidget);

      await tester.longPress(find.text('Chapter 1'));
      await tester.pumpAndSettle();

      // Now in selection mode — no Dismissible should wrap the row.
      expect(find.byType(Dismissible), findsNothing);
    },
  );

  testWidgets(
    'tap without selection mode does NOT enter selection (still routes to Reader)',
    (tester) async {
      // The test harness has no GoRouter set up, so the tap path's
      // `context.push('/reader/...')` throws. We drain that and assert
      // selection mode was NOT entered by accident.
      final seeded = await _makeSeeded();
      addTearDown(seeded.db.close);

      final service = _FakePluginService(
        details: const {
          'title': 'Test',
          'status': 'unknown',
          'genres': <String>[],
          'chapters': [
            {
              'url': 'https://example.test/ch1',
              'name': 'Chapter 1',
              'chapterNumber': 1,
              'dateUpload': null,
            },
          ],
        },
      );

      await tester.pumpWidget(
        _wrap(db: seeded.db, service: service, novelId: seeded.novelId),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Chapter 1'));
      await tester.pump();
      tester.takeException(); // discard the expected GoRouter-missing error.
      expect(find.text('1 selected'), findsNothing);
    },
  );
}
