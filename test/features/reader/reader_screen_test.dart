// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Phase 3 tests — ReaderScreen.
//
// Asserts:
//   - Happy path: chapter title + paragraphs render from the fake
//     plugin's getChapter response.
//   - RTL direction resolves from `novel.language == 'ar'`.
//   - First-load failure → inline ErrorState with Retry (no cached data).
//   - Plugin returning `{text: '...'}` is split into paragraphs.
//   - `textDirectionForLanguage` covers Arabic / Persian / Hebrew / Urdu.

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/gestures.dart' show TapGestureRecognizer;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:novel/features/reader/ui/reader_measure.dart';
import 'package:go_router/go_router.dart';
import 'package:super_sliver_list/super_sliver_list.dart';

import 'package:novel/core/database/database.dart';
import 'package:novel/core/settings/app_settings_service.dart';
import 'package:novel/core/database/database_provider.dart';
import 'package:novel/core/plugins/plugin_filters_schema.dart';
import 'package:novel/core/plugins/plugin_providers.dart';
import 'package:novel/core/plugins/plugin_service.dart';
import 'package:novel/features/history/data/history_providers.dart';
import 'package:novel/features/downloads/data/chapter_store.dart';
import 'package:novel/features/downloads/data/local_chapter_store.dart';
import 'package:novel/features/downloads/data/storage_location_service.dart';
import 'package:novel/features/reader/data/reader_notifier.dart';
import 'package:novel/features/reader/ui/reader_screen.dart';
import 'package:novel/features/reader/ui/reader_status_line.dart';
import 'package:novel/features/reader/ui/chapter_image_cache.dart';
import '../../support/fake_chapter_store.dart';
import 'package:novel/l10n/app_localizations_delegates.dart';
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

/// Serves one chapter body straight from memory.
///
/// A `LocalChapterStore` would work everywhere except here: `dart:io`
/// futures resolve on the REAL event loop, which `flutter_test`'s fake
/// clock never pumps, so the reader would sit in `AsyncLoading` and
/// `pumpAndSettle` would time out. Only `readChapter` is exercised.
class _InMemoryChapterStore implements ChapterStore {
  _InMemoryChapterStore(this.body);

  final String body;

  @override
  Future<String?> readChapter(String locator) async => body;

  @override
  noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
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
  ChapterStore? store,
}) {
  return ProviderScope(
    overrides: [
      databaseProvider.overrideWithValue(db),
      pluginServiceProvider.overrideWith((ref) async => service),
      // Only the tests that exercise reading FROM DISK need a real
      // store; the rest leave it unset so the reader takes the plugin
      // path, exactly as before.
      if (store != null)
        chapterStoreProvider.overrideWith((ref) async => store)
      else if (storeRoot != null)
        chapterStoreProvider.overrideWith(
          (ref) async => LocalChapterStore(storeRoot),
        ),
    ],
    child: MaterialApp(
      localizationsDelegates: kAppLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: ReaderScreen(chapterId: chapterId),
    ),
  );
}

void main() {
  // The test font draws every glyph a full em wide; pin the column's
  // character width to the half-em estimate so these tests keep testing
  // what they are about. The measure has its own tests.
  setUp(() => debugGlyphEmOverride = kReaderGlyphEm);
  tearDown(() => debugGlyphEmOverride = null);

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

  test('a regional tag is as right-to-left as its language', () {
    // `ar-SA` and friends used to fall through to LTR.
    expect(textDirectionForLanguage('ar-SA'), TextDirection.rtl);
    expect(textDirectionForLanguage('ar_EG'), TextDirection.rtl);
    expect(textDirectionForLanguage('fa-IR'), TextDirection.rtl);
    expect(textDirectionForLanguage('en-US'), TextDirection.ltr);
  });

  group('paragraph direction', () {
    const rtl = TextDirection.rtl;
    const ltr = TextDirection.ltr;

    test('an all-Latin line in an Arabic novel runs left to right', () {
      expect(paragraphDirection('[Level Up!]', rtl), ltr);
      expect(paragraphDirection('Status: STR 12 / AGI 20', rtl), ltr);
    });

    test('an Arabic sentence that starts with a Latin name stays RTL', () {
      // Where "first strong character" (dir=auto) gets it wrong.
      expect(paragraphDirection('John قال إنه سيأتي غدًا', rtl), rtl);
    });

    test('an all-Arabic line in an English novel runs right to left', () {
      expect(paragraphDirection('مرحبا بك', ltr), rtl);
      expect(paragraphDirection('He said: مرحبا', ltr), ltr);
    });

    test('digits and punctuation alone do not flip a line', () {
      expect(paragraphDirection('١٢٣، ...', rtl), rtl);
      expect(paragraphDirection('* * *', rtl), rtl);
      expect(paragraphDirection('١٢٣', ltr), ltr);
    });
  });

  test('stripHarakat removes the marks and nothing else', () {
    expect(stripHarakat('مَرْحَبًا بِكَ'), 'مرحبا بك');
    expect(stripHarakat('شَدَّة'), 'شدة');
    expect(stripHarakat('الرَّحْمٰن'), 'الرحمن');
    expect(stripHarakat('Level ١٢، Up!'), 'Level ١٢، Up!');
  });

  group('links in chapter text', () {
    const chapter = 'https://example.test/novel/abc/ch1';

    test('a relative link resolves against the chapter', () {
      expect(
        resolveChapterLink('/glossary', chapter).toString(),
        'https://example.test/glossary',
      );
      expect(
        resolveChapterLink('ch2', chapter).toString(),
        'https://example.test/novel/abc/ch2',
      );
    });

    test('only web links are opened', () {
      expect(resolveChapterLink('javascript:alert(1)', chapter), isNull);
      expect(resolveChapterLink('intent://x#Intent;end', chapter), isNull);
      expect(resolveChapterLink('mailto:a@b.test', chapter), isNull);
      expect(
        resolveChapterLink('https://other.test/x', chapter).toString(),
        'https://other.test/x',
      );
    });
  });

  group('top bar', () {
    Future<void> pumpAt(WidgetTester tester, Size size) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final seeded = await _makeSeeded();
      addTearDown(seeded.db.close);
      final service = _FakePluginService(
        chapterResult: const {
          'paragraphs': ['The hammer fell.'],
        },
      );
      await tester.pumpWidget(
        _wrap(db: seeded.db, service: service, chapterId: seeded.chapterId),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('phone: chapter + novel, Bookmark, the rest in a menu', (
      tester,
    ) async {
      await pumpAt(tester, const Size(360, 740));
      // Four icons left the title a few letters wide here.
      expect(find.byTooltip('Add bookmark'), findsOneWidget);
      expect(find.byIcon(Icons.public), findsNothing);
      expect(find.byIcon(Icons.home_outlined), findsNothing);
      await tester.tap(find.byTooltip('More actions'));
      await tester.pumpAndSettle();
      expect(find.text('Refresh'), findsOneWidget);
      expect(find.text('Open in WebView'), findsOneWidget);
      expect(find.text('Novel page'), findsOneWidget);
    });

    testWidgets('tablet: every action stays an icon', (tester) async {
      await pumpAt(tester, const Size(800, 1000));
      expect(find.byTooltip('More actions'), findsNothing);
      expect(find.byIcon(Icons.public), findsOneWidget);
      expect(find.byIcon(Icons.home_outlined), findsOneWidget);
    });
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

    // The novel's name sits in the top bar's second line and in the title
    // block above the text.
    expect(find.text('Test Novel'), findsNWidgets(2));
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

  /// Opens a chapter long enough to scroll, scrolls it partway — short of
  /// the 95 % that marks it read — lets the 2 s save debounce fire, then
  /// leaves the reader, which saves once more on the way out. Returns
  /// the chapter row as it ends up.
  Future<ChapterEntity> scrollPartwayAndLeave(
    WidgetTester tester,
    ({AppDatabase db, int chapterId, int novelId}) seeded,
  ) async {
    final service = _FakePluginService(
      chapterResult: {
        'paragraphs': [
          for (var i = 0; i < 200; i++)
            'Paragraph $i, long enough that the chapter has to scroll. ' * 3,
        ],
      },
    );
    await tester.pumpWidget(
      _wrap(db: seeded.db, service: service, chapterId: seeded.chapterId),
    );
    await tester.pumpAndSettle();

    final controller = tester
        .widget<SuperListView>(find.byType(SuperListView))
        .controller!;
    controller.jumpTo(controller.position.maxScrollExtent * 0.4);
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();

    return (seeded.db.select(
      seeded.db.chapters,
    )..where((t) => t.id.equals(seeded.chapterId))).getSingle();
  }

  testWidgets('scrolling partway saves where you stopped', (tester) async {
    // The control for the incognito test below: the same gesture, which
    // DOES save outside incognito. Without it that test could pass by
    // never reaching the save at all — which is exactly how the old
    // version, with a chapter too short to scroll, passed while
    // incognito was saving the position the whole time.
    final seeded = await _makeSeeded();
    addTearDown(seeded.db.close);

    final chapter = await scrollPartwayAndLeave(tester, seeded);

    expect(chapter.scrollPosition, greaterThan(0.0));
    expect(chapter.isRead, isFalse);
  });

  testWidgets(
    'a saved chapter image still draws after the cache has let it go',
    (tester) async {
      // The cache is bounded now, so an image already cached when its
      // widget was created can be evicted before the next rebuild. Such a
      // widget skipped its own read, then waited on a future it had never
      // started: the placeholder, for good.
      chapterImageCache.clear();
      addTearDown(chapterImageCache.clear);
      final seeded = await _makeSeeded();
      addTearDown(seeded.db.close);
      const imageUrl = 'https://example.test/pic.png';
      final store = FakeChapterStore();
      store.aux[chapterImageSegments(
        sourceId: 'test_plugin',
        novelUrl: 'https://example.test/novel/abc',
        novelTitle: 'Test Novel',
        imageUrl: imageUrl,
      ).join('/')] = base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk'
        'YPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
      );
      final service = _FakePluginService(
        chapterResult: const {
          'html': '<p>Before</p><img src="$imageUrl" alt="Map"><p>After</p>',
        },
      );

      Widget reader() => _wrap(
        db: seeded.db,
        service: service,
        chapterId: seeded.chapterId,
        store: store,
      );
      await tester.pumpWidget(reader());
      await tester.pumpAndSettle();
      // Reopen it: this image widget is born with its picture cached.
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(reader());
      await tester.pumpAndSettle();
      final saved = find.byWidgetPredicate(
        (w) => w is Image && w.image is ResizeImage,
      );
      expect(saved, findsOneWidget, reason: 'the saved copy was not drawn');

      // Push it out of the cache, then rebuild everything.
      for (var i = 0; i < chapterImageCache.maxEntries; i++) {
        chapterImageCache.putHit('other$i', MemoryImage(Uint8List(1)));
      }
      // Not awaited: its future completes on the next frame, which only
      // a pump produces here.
      unawaited(tester.binding.reassembleApplication());
      await tester.pumpAndSettle();

      expect(saved, findsOneWidget, reason: 'stuck on the placeholder');
    },
  );

  // On a wide window the text column used to be a fixed 720 px, centred,
  // whatever the window and whatever the font: a maximised desktop reader
  // was a strip in the middle of the screen with no way to widen it.
  group('text column on a wide window', () {
    Future<double> columnWidth(
      WidgetTester tester, {
      ReaderTextWidth? textWidth,
      int? fontSize,
    }) async {
      tester.view.physicalSize = const Size(1920, 1080);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final seeded = await _makeSeeded();
      addTearDown(seeded.db.close);
      final svc = AppSettingsService(seeded.db);
      if (textWidth != null) await svc.setReaderTextWidth(textWidth);
      if (fontSize != null) await svc.setReaderFontSize(fontSize);
      await tester.pumpWidget(
        _wrap(
          db: seeded.db,
          service: _FakePluginService(
            chapterResult: const {
              'paragraphs': ['A paragraph of the chapter.'],
            },
          ),
          chapterId: seeded.chapterId,
        ),
      );
      await tester.pumpAndSettle();
      final width = tester.getSize(find.byType(SuperListView)).width;
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      return width;
    }

    testWidgets('by default it is a readable ~70 characters, centred', (
      tester,
    ) async {
      expect(
        await columnWidth(tester),
        ReaderTextWidth.normal.maxColumnWidth(fontSize: 18),
      );
    });

    testWidgets('the line counts the chapter\'s own characters', (
      tester,
    ) async {
      // Unpinned: the column follows the measured width of this text in
      // its font (here the test font, clamped), not a fixed half-em.
      debugGlyphEmOverride = null;
      expect(
        await columnWidth(tester),
        ReaderTextWidth.normal.maxColumnWidth(fontSize: 18, glyphEm: 0.7),
      );
    });

    testWidgets('Full gives the text the whole window', (tester) async {
      expect(await columnWidth(tester, textWidth: ReaderTextWidth.full), 1920);
    });

    testWidgets('a bigger font gets a wider column, not shorter lines', (
      tester,
    ) async {
      expect(
        await columnWidth(tester, fontSize: 24),
        ReaderTextWidth.normal.maxColumnWidth(fontSize: 24),
      );
    });

    // The width of the TEXT, not the column: the margin is padding inside
    // the column, and measuring the column is how a margin that changed
    // nothing on screen went unnoticed.
    Future<double> lineWidth(WidgetTester tester, ReaderMargin margin) async {
      tester.view.physicalSize = const Size(1920, 1080);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final seeded = await _makeSeeded();
      addTearDown(seeded.db.close);
      await AppSettingsService(seeded.db).setReaderMargin(margin);
      // Long enough to wrap, so the paragraph takes the full line width.
      final paragraph = List.filled(80, 'word').join(' ');
      await tester.pumpWidget(
        _wrap(
          db: seeded.db,
          service: _FakePluginService(
            chapterResult: {
              'paragraphs': [paragraph],
            },
          ),
          chapterId: seeded.chapterId,
        ),
      );
      await tester.pumpAndSettle();
      final width = tester
          .getSize(find.textContaining('word word', findRichText: true))
          .width;
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      return width;
    }

    testWidgets('the margin setting changes the line length', (tester) async {
      final narrow = await lineWidth(tester, ReaderMargin.narrow);
      final wide = await lineWidth(tester, ReaderMargin.wide);
      expect(
        narrow - wide,
        2 * (ReaderMargin.wide.marginPx - ReaderMargin.narrow.marginPx),
      );
    });
  });

  testWidgets('incognito mode leaves no trace of the session', (tester) async {
    // The whole promise of incognito is negative — nothing is written.
    // That is only checkable by exercising the same session that DOES
    // write normally (the test directly above) and asserting nothing
    // landed.
    final seeded = await _makeSeeded();
    addTearDown(seeded.db.close);
    await AppSettingsService(seeded.db).setIncognitoMode(true);

    final chapter = await scrollPartwayAndLeave(tester, seeded);

    expect(await seeded.db.select(seeded.db.historyEntries).get(), isEmpty);
    expect(chapter.isRead, isFalse);
    // Resuming where you left off is exactly the trace incognito exists
    // to avoid.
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
    'a second chapter of the same novel is KEPT, but the feed shows only the newest',
    (tester) async {
      // History stores a row per CHAPTER; the feed is a per-novel
      // digest built by the query. Keeping chapter 1's entry is what
      // lets History offer "remove just this chapter" and fall back
      // to it. Earlier builds deleted it here, so there was nothing
      // behind the newest entry to fall back to.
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

      // Unmount, then open chapter 2 → BOTH entries on disk now.
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      await tester.pumpWidget(_wrap(db: db, service: service, chapterId: ch2));
      await tester.pumpAndSettle();
      entries = await db.select(db.historyEntries).get();
      expect(entries.length, 2);
      expect(entries.map((e) => e.chapterId).toSet(), {ch1, ch2});

      // ...while the feed still shows the novel once, at chapter 2.
      final feed = await readHistoryFeed(db);
      expect(feed, hasLength(1));
      expect(feed.single.chapter.id, ch2);

      // Re-opening chapter 2 moves its entry rather than adding a third.
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      await tester.pumpWidget(_wrap(db: db, service: service, chapterId: ch2));
      await tester.pumpAndSettle();
      expect(await db.select(db.historyEntries).get(), hasLength(2));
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

  // ── Top-bar actions ──────────────────────────────────────────────
  //
  // A downloaded chapter is rendered from its saved file on EVERY open,
  // so refetching it would show text that silently reverts next time --
  // which is exactly how a plugin fix appeared not to work. The action
  // is therefore disabled, not hidden, so the tooltip can say why.
  group('reader top-bar actions', () {
    testWidgets('refresh is enabled, and WebView offered, when streamed', (
      tester,
    ) async {
      final seeded = await _makeSeeded();
      addTearDown(seeded.db.close);
      final service = _FakePluginService(
        chapterResult: const {
          'paragraphs': ['body'],
        },
      );

      await tester.pumpWidget(
        _wrap(db: seeded.db, service: service, chapterId: seeded.chapterId),
      );
      await tester.pumpAndSettle();

      final refresh = tester.widget<IconButton>(
        find.ancestor(
          of: find.byIcon(Icons.refresh),
          matching: find.byType(IconButton),
        ),
      );
      expect(refresh.onPressed, isNotNull);
      expect(find.byIcon(Icons.public), findsOneWidget);
    });

    testWidgets('refresh is disabled when rendering from the download', (
      tester,
    ) async {
      final seeded = await _makeSeeded();
      addTearDown(seeded.db.close);

      // The row must resolve to readable content: a `done` row whose
      // file has vanished self-heals (row dropped, source used), which
      // would make this assert the opposite of what it means to.
      await seeded.db
          .into(seeded.db.downloads)
          .insert(
            DownloadsCompanion.insert(
              chapterId: seeded.chapterId,
              status: 'done',
              localPath: const Value('saved/ch1.txt'),
            ),
          );

      await tester.pumpWidget(
        _wrap(
          db: seeded.db,
          service: _FakePluginService(throwError: StateError('must not fetch')),
          chapterId: seeded.chapterId,
          store: _InMemoryChapterStore('Saved offline body.'),
        ),
      );
      await tester.pumpAndSettle();

      // Guard: we really are on the offline path, so the disabled state
      // below is about being downloaded and not about a failed load.
      expect(find.text('Saved offline body.'), findsOneWidget);

      final refresh = tester.widget<IconButton>(
        find.ancestor(
          of: find.byIcon(Icons.refresh),
          matching: find.byType(IconButton),
        ),
      );
      expect(refresh.onPressed, isNull);
      // The WebView action stays available -- signing in is still useful
      // with a chapter saved.
      expect(find.byIcon(Icons.public), findsOneWidget);
    });
  });

  testWidgets('reading time is credited to one entry, never doubled', (
    tester,
  ) async {
    // One row per chapter is the intended invariant but nothing enforces
    // it: `MigrationService` repoints entries onto the matched chapter
    // unconditionally, so a novel read on two sources can end up with
    // two rows for one chapter. A bare `WHERE chapter_id = ?` would then
    // count the same session twice in the library's time-read total.
    final seeded = await _makeSeeded();
    addTearDown(seeded.db.close);
    final db = seeded.db;
    for (var i = 0; i < 2; i++) {
      await db
          .into(db.historyEntries)
          .insert(
            HistoryEntriesCompanion.insert(
              chapterId: seeded.chapterId,
              readAt: DateTime(2024, 1, 1 + i),
            ),
          );
    }

    // The app's own helper, not a copy of its SQL — a test that restates
    // the statement it is checking would pass against a broken app.
    await addReadingDuration(db, seeded.chapterId, const Duration(minutes: 1));

    final rows = await db.select(db.historyEntries).get();
    expect(rows, hasLength(2));
    final credited = rows
        .map((r) => r.readingDurationMs ?? 0)
        .fold<int>(0, (a, b) => a + b);
    expect(credited, 60000, reason: 'the session is counted once, not twice');
  });

  group('keep screen on', () {
    late List<bool> wakelock;
    setUp(() {
      wakelock = [];
      readerWakelock = (on) async => wakelock.add(on);
    });
    tearDown(() => readerWakelock = (on) async {});

    testWidgets('on by default, and let go after 10 untouched minutes', (
      tester,
    ) async {
      final seeded = await _makeSeeded();
      addTearDown(seeded.db.close);
      await tester.pumpWidget(
        _wrap(
          db: seeded.db,
          service: _FakePluginService(
            chapterResult: const {
              'paragraphs': ['Text.'],
            },
          ),
          chapterId: seeded.chapterId,
        ),
      );
      await tester.pumpAndSettle();
      expect(wakelock, [true]);

      // A touch at 9 minutes restarts the clock...
      await tester.pump(const Duration(minutes: 9));
      await tester.tapAt(const Offset(400, 300));
      await tester.pump(const Duration(minutes: 9));
      expect(wakelock, [true], reason: 'released while still being read');

      // ...and 10 minutes after the last one, the system takes over.
      await tester.pump(const Duration(minutes: 2));
      expect(wakelock, [true, false]);

      // The next touch takes it again.
      await tester.tapAt(const Offset(400, 300));
      await tester.pump();
      expect(wakelock, [true, false, true]);
    });

    testWidgets('off means the screen is never held', (tester) async {
      final seeded = await _makeSeeded();
      addTearDown(seeded.db.close);
      await AppSettingsService(seeded.db).setReaderKeepScreenOn(false);
      await tester.pumpWidget(
        _wrap(
          db: seeded.db,
          service: _FakePluginService(
            chapterResult: const {
              'paragraphs': ['Text.'],
            },
          ),
          chapterId: seeded.chapterId,
        ),
      );
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(400, 300));
      await tester.pump();

      expect(wakelock, isNot(contains(true)));
    });
  });

  group('resume to the paragraph', () {
    Map<String, dynamic> numbered(int count) => {
      'paragraphs': [
        for (var i = 0; i < count; i++)
          'P$i — a paragraph long enough to wrap onto a second line or so.',
      ],
    };

    Finder para(int i) => find.textContaining('P$i —', findRichText: true);

    /// The paragraph at the top of the screen: the first one, among those
    /// laid out, whose bottom is below the top of the list's viewport.
    int topParagraph(WidgetTester tester) {
      final listTop = tester.getTopLeft(find.byType(SuperListView)).dy;
      for (var i = 0; i < 400; i++) {
        final f = para(i);
        if (f.evaluate().isEmpty) continue;
        if (tester.getBottomLeft(f).dy > listTop) return i;
      }
      fail('no paragraph on screen');
    }

    Future<void> open(
      WidgetTester tester,
      AppDatabase db,
      int chapterId,
      Map<String, dynamic> body,
    ) async {
      await tester.pumpWidget(
        _wrap(
          db: db,
          service: _FakePluginService(chapterResult: body),
          chapterId: chapterId,
        ),
      );
      await tester.pumpAndSettle();
    }

    /// Scrolls a good way into the chapter and returns the paragraph that
    /// ends up at the top.
    Future<int> scrollIn(WidgetTester tester) async {
      final controller = tester
          .widget<SuperListView>(find.byType(SuperListView))
          .controller!;
      controller.jumpTo(4000);
      await tester.pumpAndSettle();
      final top = topParagraph(tester);
      expect(top, greaterThan(20), reason: 'setup: not far enough in');
      return top;
    }

    testWidgets('a chapter that grew still reopens on the same paragraph', (
      tester,
    ) async {
      // A fraction of the chapter's length lands twice as far in once the
      // chapter has doubled; the paragraph does not move.
      final seeded = await _makeSeeded();
      addTearDown(seeded.db.close);
      await open(tester, seeded.db, seeded.chapterId, numbered(200));
      final top = await scrollIn(tester);
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();

      await open(tester, seeded.db, seeded.chapterId, numbered(400));

      expect(topParagraph(tester), inInclusiveRange(top - 1, top + 1));
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    });

    testWidgets('scrolling leaves the chapter row alone until you leave', (
      tester,
    ) async {
      // Every write to `chapters` wakes everything watching it. The
      // paragraph is saved as you pause; the fraction when you go.
      final seeded = await _makeSeeded();
      addTearDown(seeded.db.close);
      await open(tester, seeded.db, seeded.chapterId, numbered(200));
      final top = await scrollIn(tester);
      await tester.pump(const Duration(seconds: 3));

      final whileReading = await (seeded.db.select(
        seeded.db.chapters,
      )..where((t) => t.id.equals(seeded.chapterId))).getSingle();
      expect(whileReading.scrollPosition, 0.0);
      final place = await seeded.db
          .select(seeded.db.readingPositions)
          .getSingle();
      // Item 0 is the title block, so paragraph N is item N + 1.
      expect(place.item, top + 1);

      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      final after = await (seeded.db.select(
        seeded.db.chapters,
      )..where((t) => t.id.equals(seeded.chapterId))).getSingle();
      expect(after.scrollPosition, greaterThan(0.0));
    });

    testWidgets('a bigger font keeps the same paragraph at the top', (
      tester,
    ) async {
      final seeded = await _makeSeeded();
      addTearDown(seeded.db.close);
      await open(tester, seeded.db, seeded.chapterId, numbered(200));
      final top = await scrollIn(tester);

      // Scrolling down hid the dock; a tap on the page brings it back.
      await tester.tapAt(const Offset(200, 300));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.tune_outlined));
      await tester.pumpAndSettle();
      // The font-size slider is the first one in the sheet.
      await tester.drag(find.byType(Slider).first, const Offset(300, 0));
      await tester.pumpAndSettle();

      expect(topParagraph(tester), inInclusiveRange(top - 1, top + 1));
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    });
  });

  group('clock and battery', () {
    late Future<int?> Function() original;
    setUp(() {
      original = readerBatteryLevel;
      readerBatteryLevel = () async => 76;
    });
    tearDown(() => readerBatteryLevel = original);

    Future<void> openAndHideChrome(
      WidgetTester tester, {
      bool immersive = true,
      bool setting = true,
    }) async {
      final seeded = await _makeSeeded();
      addTearDown(seeded.db.close);
      final svc = AppSettingsService(seeded.db);
      await svc.setReaderImmersive(immersive);
      await svc.setReaderShowClockBattery(setting);
      await tester.pumpWidget(
        _wrap(
          db: seeded.db,
          service: _FakePluginService(
            chapterResult: const {
              'paragraphs': ['Text.'],
            },
          ),
          chapterId: seeded.chapterId,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(ReaderStatusLine), findsNothing, reason: 'chrome up');
      await tester.tapAt(const Offset(400, 300)); // hide the chrome
      await tester.pumpAndSettle();
    }

    testWidgets('full screen shows the time and the battery', (tester) async {
      await openAndHideChrome(tester);

      expect(find.byType(ReaderStatusLine), findsOneWidget);
      expect(find.textContaining('76%'), findsOneWidget);

      await tester.tapAt(const Offset(400, 300)); // chrome back
      await tester.pumpAndSettle();
      expect(find.byType(ReaderStatusLine), findsNothing);
    });

    testWidgets('not while the system bar still shows a clock', (tester) async {
      await openAndHideChrome(tester, immersive: false);
      expect(find.byType(ReaderStatusLine), findsNothing);
    });

    testWidgets('not when switched off', (tester) async {
      await openAndHideChrome(tester, setting: false);
      expect(find.byType(ReaderStatusLine), findsNothing);
    });

    testWidgets('a PC with no battery shows just the time', (tester) async {
      readerBatteryLevel = () async => null;
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: ReaderStatusLine(textColor: null, backgroundColor: null),
          ),
        ),
      );
      await tester.pump();

      expect(find.textContaining('%'), findsNothing);
      expect(find.textContaining(':'), findsOneWidget);
    });
  });

  group('reader fixes (R1)', () {
    Map<String, dynamic> longChapter() => {
      'paragraphs': [
        for (var i = 0; i < 120; i++)
          'Paragraph $i, long enough that the chapter has to scroll. ' * 3,
      ],
    };

    Future<ChapterEntity> chapterRow(AppDatabase db, int id) =>
        (db.select(db.chapters)..where((t) => t.id.equals(id))).getSingle();

    Future<void> open(
      WidgetTester tester,
      ({AppDatabase db, int chapterId, int novelId}) seeded,
      Map<String, dynamic> body,
    ) async {
      await tester.pumpWidget(
        _wrap(
          db: seeded.db,
          service: _FakePluginService(chapterResult: body),
          chapterId: seeded.chapterId,
        ),
      );
      await tester.pumpAndSettle();
    }

    RichText richTextFor(WidgetTester tester, String plain) =>
        tester.widget<RichText>(
          find.byWidgetPredicate(
            (w) => w is RichText && w.text.toPlainText() == plain,
          ),
        );

    testWidgets('a chapter shorter than the screen is counted as read', (
      tester,
    ) async {
      // It never scrolls, so the 95 % rule never ran and it stayed unread
      // however many times it was opened.
      final seeded = await _makeSeeded();
      addTearDown(seeded.db.close);
      await open(tester, seeded, const {
        'paragraphs': ['A short chapter.'],
      });

      await tester.pump(const Duration(seconds: 3));

      expect((await chapterRow(seeded.db, seeded.chapterId)).isRead, isTrue);
    });

    testWidgets('a chapter that scrolls is NOT read just for being opened', (
      tester,
    ) async {
      final seeded = await _makeSeeded();
      addTearDown(seeded.db.close);
      await open(tester, seeded, longChapter());

      await tester.pump(const Duration(seconds: 3));

      expect((await chapterRow(seeded.db, seeded.chapterId)).isRead, isFalse);
    });

    testWidgets('progress shows on open, before any scrolling', (tester) async {
      final seeded = await _makeSeeded();
      addTearDown(seeded.db.close);
      await open(tester, seeded, longChapter());

      expect(find.textContaining('· 0%'), findsWidgets);
    });

    testWidgets('the bookmark button bookmarks the chapter', (tester) async {
      final seeded = await _makeSeeded();
      addTearDown(seeded.db.close);
      await open(tester, seeded, const {
        'paragraphs': ['Text.'],
      });

      await tester.tap(find.byTooltip('Add bookmark'));
      await tester.pumpAndSettle();

      expect(
        (await chapterRow(seeded.db, seeded.chapterId)).isBookmarked,
        isTrue,
      );
      expect(find.byTooltip('Remove bookmark'), findsOneWidget);
    });

    testWidgets('chapters that arrive while reading reach Next', (
      tester,
    ) async {
      // The chapter list was read once, at load, so Next stayed disabled
      // on what had been the last chapter.
      final seeded = await _makeSeeded();
      addTearDown(seeded.db.close);
      await open(tester, seeded, const {
        'paragraphs': ['Text.'],
      });
      IconButton next() => tester.widget<IconButton>(
        find.widgetWithIcon(IconButton, Icons.skip_next_outlined),
      );
      expect(next().onPressed, isNull);

      await seeded.db
          .into(seeded.db.chapters)
          .insert(
            ChaptersCompanion.insert(
              novelId: seeded.novelId,
              url: 'https://example.test/novel/abc/ch2',
              name: 'Chapter 2',
              chapterNumber: const Value(2),
              sourceOrder: const Value(1),
            ),
          );
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();

      expect(next().onPressed, isNotNull);
    });

    testWidgets('an all-Latin line in an Arabic novel runs left to right', (
      tester,
    ) async {
      final seeded = await _makeSeeded(language: 'ar');
      addTearDown(seeded.db.close);
      await open(tester, seeded, const {
        'paragraphs': ['هذا نص عربي', '[Level Up!]'],
      });

      expect(
        richTextFor(tester, '[Level Up!]').textDirection,
        TextDirection.ltr,
      );
      expect(
        richTextFor(tester, 'هذا نص عربي').textDirection,
        TextDirection.rtl,
      );
    });

    testWidgets('harakat can be hidden', (tester) async {
      final seeded = await _makeSeeded(language: 'ar');
      addTearDown(seeded.db.close);
      await AppSettingsService(seeded.db).setReaderHideHarakat(true);
      await open(tester, seeded, const {
        'paragraphs': ['مَرْحَبًا بِكَ'],
      });

      expect(find.text('مرحبا بك', findRichText: true), findsOneWidget);
    });

    testWidgets('a link in the text can be tapped', (tester) async {
      final seeded = await _makeSeeded();
      addTearDown(seeded.db.close);
      await open(tester, seeded, const {
        'html': '<p>Read <a href="/glossary">the glossary</a> first.</p>',
      });

      final spans = <TextSpan>[];
      richTextFor(tester, 'Read the glossary first.').text.visitChildren((s) {
        if (s is TextSpan) spans.add(s);
        return true;
      });
      final link = spans.singleWhere((s) => s.text == 'the glossary');
      expect(link.recognizer, isA<TapGestureRecognizer>());
      expect(
        spans.where((s) => s.text != 'the glossary').map((s) => s.recognizer),
        everyElement(isNull),
      );
    });

    testWidgets('the chapter title follows the text size', (tester) async {
      final seeded = await _makeSeeded();
      addTearDown(seeded.db.close);
      await AppSettingsService(seeded.db).setReaderFontSize(24);
      await open(tester, seeded, const {
        'paragraphs': ['Text.'],
      });

      final title = tester.widget<Text>(
        find.byWidgetPredicate(
          (w) =>
              w is Text &&
              w.data == 'Chapter 1: The Forge' &&
              w.textAlign == TextAlign.center,
        ),
      );
      expect(title.style?.fontSize, 30);
    });

    testWidgets('Space and End move through the chapter', (tester) async {
      final seeded = await _makeSeeded();
      addTearDown(seeded.db.close);
      await open(tester, seeded, longChapter());
      final controller = tester
          .widget<SuperListView>(find.byType(SuperListView))
          .controller!;

      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pumpAndSettle();
      expect(controller.offset, greaterThan(0));

      await tester.sendKeyEvent(LogicalKeyboardKey.end);
      await tester.pumpAndSettle();
      expect(controller.offset, controller.position.maxScrollExtent);
    });

    for (final (language, key) in [
      ('en', LogicalKeyboardKey.arrowRight),
      ('ar', LogicalKeyboardKey.arrowLeft),
    ]) {
      testWidgets('$key opens the next chapter in a "$language" novel', (
        tester,
      ) async {
        // In a right-to-left novel the next chapter lies to the left, as
        // the next page of an Arabic book does.
        final seeded = await _makeSeeded(language: language);
        addTearDown(seeded.db.close);
        final second = await seeded.db
            .into(seeded.db.chapters)
            .insert(
              ChaptersCompanion.insert(
                novelId: seeded.novelId,
                url: 'https://example.test/novel/abc/ch2',
                name: 'Chapter 2: The Road',
                chapterNumber: const Value(2),
                sourceOrder: const Value(1),
              ),
            );
        final router = GoRouter(
          initialLocation: '/reader/${seeded.chapterId}',
          routes: [
            GoRoute(
              path: '/reader/:id',
              builder: (_, s) {
                final id = int.parse(s.pathParameters['id']!);
                return ReaderScreen(key: ValueKey(id), chapterId: id);
              },
            ),
          ],
        );
        addTearDown(router.dispose);
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              databaseProvider.overrideWithValue(seeded.db),
              pluginServiceProvider.overrideWith(
                (ref) async => _FakePluginService(
                  chapterResult: const {
                    'paragraphs': ['Text.'],
                  },
                ),
              ),
            ],
            child: MaterialApp.router(
              routerConfig: router,
              localizationsDelegates: kAppLocalizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.sendKeyEvent(key);
        await tester.pumpAndSettle();

        expect(
          router.routerDelegate.currentConfiguration.uri.path,
          '/reader/$second',
        );
      });
    }
  });
}
