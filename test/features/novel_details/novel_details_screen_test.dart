// Phase 4.3 tests — NovelDetailsScreen.
//
// Asserts:
//   - Happy path: novel header (author, status, genres) + chapter list
//     render from the fake plugin's getNovelDetails response.
//   - Add-to-library toggle flips visible state AND persists to DB.
//   - First-load failure → inline ErrorState with Retry (no cached data).
//   - Tapping a chapter row shows the Phase 3 placeholder SnackBar.

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:novel/core/database/database.dart';
import 'package:novel/core/database/database_provider.dart';
import 'package:novel/core/plugins/plugin_providers.dart';
import 'package:novel/core/plugins/plugin_service.dart';
import 'package:novel/features/novel_details/data/novel_details_notifier.dart';
import 'package:novel/features/novel_details/ui/novel_details_screen.dart';
import 'package:novel/l10n/generated/app_localizations.dart';

class _FakePluginService implements PluginService {
  _FakePluginService({this.details, this.throwError});

  final Map<String, dynamic>? details;
  final Object? throwError;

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
    int page,
  ) async => throw UnimplementedError();

  @override
  Future<List<Map<String, dynamic>>> getLatest(
    String pluginId,
    int page,
  ) async => throw UnimplementedError();

  @override
  Future<List<Map<String, dynamic>>> search(
    String pluginId,
    String query,
    int page,
  ) async => throw UnimplementedError();

  @override
  Future<Map<String, dynamic>> getChapter(
    String pluginId,
    String chapterUrl,
  ) async => throw UnimplementedError();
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
}) {
  return ProviderScope(
    overrides: [
      databaseProvider.overrideWithValue(db),
      pluginServiceProvider.overrideWith((ref) async => service),
    ],
    child: MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: NovelDetailsScreen(novelId: novelId),
    ),
  );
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
                localizationsDelegates:
                    AppLocalizations.localizationsDelegates,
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

  testWidgets('tapping a chapter row shows the Phase 3 placeholder SnackBar', (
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

    await tester.tap(find.text('Chapter 1'));
    await tester.pump(); // Start the SnackBar animation.

    expect(find.text('Reader coming in Phase 3'), findsOneWidget);
  });
}
