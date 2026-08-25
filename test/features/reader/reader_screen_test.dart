// Phase 3 tests — ReaderScreen.
//
// Asserts:
//   - Happy path: chapter title + paragraphs render from the fake
//     plugin's getChapter response.
//   - RTL direction resolves from `novel.language == 'ar'`.
//   - First-load failure → inline ErrorState with Retry (no cached data).
//   - Plugin returning `{text: '...'}` is split into paragraphs.
//   - `textDirectionForLanguage` covers Arabic / Persian / Hebrew / Urdu.

import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'package:novel/core/database/database.dart';
import 'package:novel/core/settings/app_settings_service.dart';
import 'package:novel/core/database/database_provider.dart';
import 'package:novel/core/plugins/plugin_filters_schema.dart';
import 'package:novel/core/plugins/plugin_providers.dart';
import 'package:novel/core/plugins/plugin_service.dart';
import 'package:novel/features/downloads/data/local_chapter_store.dart';
import 'package:novel/features/downloads/data/storage_location_service.dart';
import 'package:novel/features/reader/data/reader_notifier.dart';
import 'package:novel/features/reader/ui/reader_screen.dart';
import 'package:novel/l10n/generated/app_localizations.dart';

class _FakePluginService implements PluginService {
  _FakePluginService({this.chapterResult, this.throwError});

  final Map<String, dynamic>? chapterResult;
  final Object? throwError;

  @override
  Future<Map<String, dynamic>> getChapter(
    String pluginId,
    String chapterUrl,
  ) async {
    if (throwError != null) throw throwError!;
    return chapterResult ?? const <String, dynamic>{};
  }

  // Unused by Reader — stubs that throw if hit unexpectedly.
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
  Future<Map<String, dynamic>> getNovelDetails(
    String pluginId,
    String novelUrl,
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

Future<({AppDatabase db, int chapterId, int novelId})> _makeSeeded({
  String language = 'en',
  String chapterName = 'Chapter 1: The Forge',
}) async {
  final db = AppDatabase.forTesting(NativeDatabase.memory());
  final novelId = await db
      .into(db.novels)
      .insert(
        NovelsCompanion.insert(
          sourceId: 'test_plugin',
          url: 'https://example.test/novel/abc',
          title: 'Test Novel',
          language: Value(language),
        ),
      );
  final chapterId = await db
      .into(db.chapters)
      .insert(
        ChaptersCompanion.insert(
          novelId: novelId,
          url: 'https://example.test/novel/abc/ch1',
          name: chapterName,
          chapterNumber: const Value(1),
          sourceOrder: const Value(0),
        ),
      );
  return (db: db, chapterId: chapterId, novelId: novelId);
}

Widget _wrap({
  required AppDatabase db,
  required PluginService service,
  required int chapterId,
  Directory? storeRoot,
}) {
  return ProviderScope(
    overrides: [
      databaseProvider.overrideWithValue(db),
      pluginServiceProvider.overrideWith((ref) async => service),
      // Only the tests that exercise reading FROM DISK need a real
      // store; the rest leave it unset so the reader takes the plugin
      // path, exactly as before.
      if (storeRoot != null)
        chapterStoreProvider.overrideWith(
          (ref) async => LocalChapterStore(storeRoot),
        ),
    ],
    child: MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: ReaderScreen(chapterId: chapterId),
    ),
  );
}

void main() {
  test('textDirectionForLanguage maps RTL languages', () {
    expect(textDirectionForLanguage('ar'), TextDirection.rtl);
    expect(textDirectionForLanguage('AR'), TextDirection.rtl);
    expect(textDirectionForLanguage('fa'), TextDirection.rtl);
    expect(textDirectionForLanguage('he'), TextDirection.rtl);
    expect(textDirectionForLanguage('ur'), TextDirection.rtl);
    expect(textDirectionForLanguage('en'), TextDirection.ltr);
    expect(textDirectionForLanguage(null), TextDirection.ltr);
    expect(textDirectionForLanguage(''), TextDirection.ltr);
  });

  testWidgets('renders chapter title and paragraphs from plugin response', (
    tester,
  ) async {
    final seeded = await _makeSeeded();
    addTearDown(seeded.db.close);

    final service = _FakePluginService(
      chapterResult: const {
        'paragraphs': [
          'The hammer fell.',
          'Sparks scattered across the forge floor.',
          'He bent to pick them up.',
        ],
      },
    );

    await tester.pumpWidget(
      _wrap(db: seeded.db, service: service, chapterId: seeded.chapterId),
    );
    await tester.pumpAndSettle();

    expect(find.text('Test Novel'), findsOneWidget);
    expect(find.text('Chapter 1: The Forge'), findsAtLeast(1));
    expect(find.text('The hammer fell.'), findsOneWidget);
    expect(
      find.text('Sparks scattered across the forge floor.'),
      findsOneWidget,
    );
    expect(find.text('He bent to pick them up.'), findsOneWidget);
  });

  testWidgets('splits a `text` response into paragraphs on blank lines', (
    tester,
  ) async {
    final seeded = await _makeSeeded();
    addTearDown(seeded.db.close);

    final service = _FakePluginService(
      chapterResult: const {
        'text': 'First paragraph.\n\nSecond paragraph.\n\nThird paragraph.',
      },
    );

    await tester.pumpWidget(
      _wrap(db: seeded.db, service: service, chapterId: seeded.chapterId),
    );
    await tester.pumpAndSettle();

    expect(find.text('First paragraph.'), findsOneWidget);
    expect(find.text('Second paragraph.'), findsOneWidget);
    expect(find.text('Third paragraph.'), findsOneWidget);
  });

  testWidgets('resolves TextDirection.rtl when novel.language == "ar"', (
    tester,
  ) async {
    final seeded = await _makeSeeded(language: 'ar');
    addTearDown(seeded.db.close);

    final service = _FakePluginService(
      chapterResult: const {
        'paragraphs': ['نص عربي تجريبي.'],
      },
    );

    await tester.pumpWidget(
      _wrap(db: seeded.db, service: service, chapterId: seeded.chapterId),
    );
    await tester.pumpAndSettle();

    // The reader wraps its Scaffold in a Directionality with the
    // resolved direction — find the FIRST Directionality below the
    // ReaderScreen and verify its `textDirection`.
    final readerDirectionality = tester.widget<Directionality>(
      find
          .descendant(
            of: find.byType(ReaderScreen),
            matching: find.byType(Directionality),
          )
          .first,
    );
    expect(readerDirectionality.textDirection, TextDirection.rtl);
  });

  testWidgets('first-load failure renders inline ErrorState with Retry', (
    tester,
  ) async {
    final seeded = await _makeSeeded();
    addTearDown(seeded.db.close);

    final service = _FakePluginService(throwError: Exception('boom'));

    await tester.pumpWidget(
      _wrap(db: seeded.db, service: service, chapterId: seeded.chapterId),
    );
    await tester.pumpAndSettle();

    expect(find.text("Couldn't load this chapter."), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
  });

  group('rich text', () {
    testWidgets('a plugin sending html renders styled runs', (tester) async {
      final seeded = await _makeSeeded();
      addTearDown(seeded.db.close);

      await tester.pumpWidget(
        _wrap(
          db: seeded.db,
          service: _FakePluginService(
            chapterResult: const {
              'html': '<p>He said <em>run</em> and she <b>ran</b>.</p>',
            },
          ),
          chapterId: seeded.chapterId,
        ),
      );
      await tester.pumpAndSettle();

      // One paragraph, one Text.rich — the styling lives in the spans,
      // so assert on the assembled plain text plus the span styles.
      final rich = tester.widget<Text>(
        find.byWidgetPredicate(
          (w) =>
              w is Text &&
              w.textSpan?.toPlainText().contains('He said') == true,
        ),
      );
      final span = rich.textSpan! as TextSpan;
      expect(span.toPlainText(), 'He said run and she ran.');

      final children = span.children!.cast<TextSpan>();
      expect(
        children.firstWhere((c) => c.text == 'run').style?.fontStyle,
        FontStyle.italic,
      );
      expect(
        children.firstWhere((c) => c.text == 'ran').style?.fontWeight,
        FontWeight.w700,
      );
    });

    testWidgets('a plain plugin still renders exactly as before', (
      tester,
    ) async {
      // The regression that matters: rich text must be invisible to
      // every plugin that never opts into it.
      final seeded = await _makeSeeded();
      addTearDown(seeded.db.close);

      await tester.pumpWidget(
        _wrap(
          db: seeded.db,
          service: _FakePluginService(
            chapterResult: const {
              'paragraphs': ['The hammer fell.', 'Sparks scattered.'],
            },
          ),
          chapterId: seeded.chapterId,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('The hammer fell.'), findsOneWidget);
      expect(find.text('Sparks scattered.'), findsOneWidget);
    });
  });

  group('download-ahead', () {
    /// Adds [count] further chapters after the seeded one, so there is
    /// something ahead to queue.
    Future<List<int>> addFollowing(
      AppDatabase db,
      int novelId, {
      int count = 5,
      bool read = false,
    }) async {
      final ids = <int>[];
      for (var i = 1; i <= count; i++) {
        ids.add(
          await db
              .into(db.chapters)
              .insert(
                ChaptersCompanion.insert(
                  novelId: novelId,
                  url: 'https://example.test/novel/abc/ch${i + 1}',
                  name: 'Chapter ${i + 1}',
                  sourceOrder: Value(i),
                  isRead: Value(read),
                ),
              ),
        );
      }
      return ids;
    }

    testWidgets('queues nothing when the setting is off (the default)', (
      tester,
    ) async {
      // Opt-in matters: this spends the user's data and storage, so a
      // fresh install must never do it on its own.
      final seeded = await _makeSeeded();
      addTearDown(seeded.db.close);
      await addFollowing(seeded.db, seeded.novelId);

      await tester.pumpWidget(
        _wrap(
          db: seeded.db,
          service: _FakePluginService(
            chapterResult: const {
              'paragraphs': ['Body.'],
            },
          ),
          chapterId: seeded.chapterId,
        ),
      );
      await tester.pumpAndSettle();

      expect(await seeded.db.select(seeded.db.downloads).get(), isEmpty);
    });

    testWidgets('queues exactly N unread chapters that follow', (tester) async {
      final seeded = await _makeSeeded();
      addTearDown(seeded.db.close);
      final following = await addFollowing(seeded.db, seeded.novelId);
      await AppSettingsService(seeded.db).setDownloadAhead(2);

      await tester.pumpWidget(
        _wrap(
          db: seeded.db,
          service: _FakePluginService(
            chapterResult: const {
              'paragraphs': ['Body.'],
            },
          ),
          chapterId: seeded.chapterId,
        ),
      );
      await tester.pumpAndSettle();

      final rows = await seeded.db.select(seeded.db.downloads).get();
      // The next two, in order — not the chapter being read, and not
      // more than asked for.
      expect(rows.map((r) => r.chapterId).toSet(), {
        following[0],
        following[1],
      });
    });

    testWidgets('skips chapters already read', (tester) async {
      // Queueing something the user has finished wastes the slot that
      // should have gone to what they are about to read.
      final seeded = await _makeSeeded();
      addTearDown(seeded.db.close);
      await addFollowing(seeded.db, seeded.novelId, count: 3, read: true);
      await AppSettingsService(seeded.db).setDownloadAhead(3);

      await tester.pumpWidget(
        _wrap(
          db: seeded.db,
          service: _FakePluginService(
            chapterResult: const {
              'paragraphs': ['Body.'],
            },
          ),
          chapterId: seeded.chapterId,
        ),
      );
      await tester.pumpAndSettle();

      expect(await seeded.db.select(seeded.db.downloads).get(), isEmpty);
    });
  });

  testWidgets('incognito mode leaves no trace of the session', (tester) async {
    // The whole promise of incognito is negative — nothing is written.
    // That is only checkable by exercising the same mount that DOES
    // write a row normally (the test directly above) and asserting the
    // table stays empty.
    final seeded = await _makeSeeded();
    addTearDown(seeded.db.close);
    await AppSettingsService(seeded.db).setIncognitoMode(true);

    final service = _FakePluginService(
      chapterResult: const {
        'paragraphs': ['Short body — no scrolling required.'],
      },
    );

    await tester.pumpWidget(
      _wrap(db: seeded.db, service: service, chapterId: seeded.chapterId),
    );
    await tester.pumpAndSettle();

    expect(await seeded.db.select(seeded.db.historyEntries).get(), isEmpty);
    final chapter = await (seeded.db.select(
      seeded.db.chapters,
    )..where((t) => t.id.equals(seeded.chapterId))).getSingle();
    expect(chapter.isRead, isFalse);
    // Position is deliberately not saved either: resuming where you left
    // off is exactly the trace incognito exists to avoid.
    expect(chapter.scrollPosition, 0.0);
  });

  testWidgets(
    'mounting the Reader inserts a history entry even without scrolling',
    (tester) async {
      // Regression: previously `markAsRead` was the only path that wrote
      // a `history_entries` row, but it only fires at 95 % scroll —
      // short chapters that didn't need scrolling never made it into
      // the History feed. `recordOpen` now fires once per mount.
      final seeded = await _makeSeeded();
      addTearDown(seeded.db.close);

      final service = _FakePluginService(
        chapterResult: const {
          'paragraphs': ['Short body — no scrolling required.'],
        },
      );

      expect(await seeded.db.select(seeded.db.historyEntries).get(), isEmpty);

      await tester.pumpWidget(
        _wrap(db: seeded.db, service: service, chapterId: seeded.chapterId),
      );
      await tester.pumpAndSettle();

      final entries = await seeded.db.select(seeded.db.historyEntries).get();
      expect(entries.length, 1);
      expect(entries.first.chapterId, seeded.chapterId);
      // recordOpen does NOT flip isRead — that's still markAsRead's job.
      final chapter = await (seeded.db.select(
        seeded.db.chapters,
      )..where((t) => t.id.equals(seeded.chapterId))).getSingle();
      expect(chapter.isRead, isFalse);
    },
  );

  testWidgets(
    'opening a second chapter of the same novel replaces the prior history entry (per-novel dedup)',
    (tester) async {
      // Mihon-style: one history row per novel pointing at the
      // most-recently-opened chapter. Opening chapter 2 should remove
      // chapter 1's entry, not stack alongside it.
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final novelId = await db
          .into(db.novels)
          .insert(
            NovelsCompanion.insert(
              sourceId: 'test_plugin',
              url: 'https://example.test/novel/abc',
              title: 'Test Novel',
            ),
          );
      final ch1 = await db
          .into(db.chapters)
          .insert(
            ChaptersCompanion.insert(
              novelId: novelId,
              url: 'https://example.test/novel/abc/ch1',
              name: 'Chapter 1',
            ),
          );
      final ch2 = await db
          .into(db.chapters)
          .insert(
            ChaptersCompanion.insert(
              novelId: novelId,
              url: 'https://example.test/novel/abc/ch2',
              name: 'Chapter 2',
            ),
          );

      final service = _FakePluginService(
        chapterResult: const {
          'paragraphs': ['body'],
        },
      );

      // Open chapter 1 → one history entry pointing at ch1.
      await tester.pumpWidget(_wrap(db: db, service: service, chapterId: ch1));
      await tester.pumpAndSettle();
      var entries = await db.select(db.historyEntries).get();
      expect(entries.length, 1);
      expect(entries.first.chapterId, ch1);

      // Unmount, then open chapter 2 → ch1's row removed, ch2's added.
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      await tester.pumpWidget(_wrap(db: db, service: service, chapterId: ch2));
      await tester.pumpAndSettle();
      entries = await db.select(db.historyEntries).get();
      expect(entries.length, 1);
      expect(entries.first.chapterId, ch2);
    },
  );

  testWidgets(
    'opening chapters of two different novels produces two history entries',
    (tester) async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final novelA = await db
          .into(db.novels)
          .insert(
            NovelsCompanion.insert(
              sourceId: 'test_plugin',
              url: 'https://example.test/novel/a',
              title: 'Novel A',
            ),
          );
      final novelB = await db
          .into(db.novels)
          .insert(
            NovelsCompanion.insert(
              sourceId: 'test_plugin',
              url: 'https://example.test/novel/b',
              title: 'Novel B',
            ),
          );
      final chA = await db
          .into(db.chapters)
          .insert(
            ChaptersCompanion.insert(
              novelId: novelA,
              url: 'https://example.test/novel/a/ch1',
              name: 'A1',
            ),
          );
      final chB = await db
          .into(db.chapters)
          .insert(
            ChaptersCompanion.insert(
              novelId: novelB,
              url: 'https://example.test/novel/b/ch1',
              name: 'B1',
            ),
          );

      final service = _FakePluginService(
        chapterResult: const {
          'paragraphs': ['body'],
        },
      );

      await tester.pumpWidget(_wrap(db: db, service: service, chapterId: chA));
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      await tester.pumpWidget(_wrap(db: db, service: service, chapterId: chB));
      await tester.pumpAndSettle();

      final entries = await db.select(db.historyEntries).get();
      expect(entries.length, 2);
      final chapterIds = entries.map((e) => e.chapterId).toSet();
      expect(chapterIds, {chA, chB});
    },
  );
}
