// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Self-healing when a downloaded chapter's file has vanished.
//
// Chapters live in a folder the USER owns, so they can delete one from a
// file manager at any time. The reported bug was that the app kept
// showing such a chapter as downloaded — which also made it
// un-redownloadable, because the queue skips rows already marked `done`.
//
// `DownloadService.reindexStorage` fixes that in bulk; this covers the
// incremental half, where simply OPENING the chapter corrects the record.
//
// Deliberately exercised through the notifier rather than the widget:
// the behaviour is entirely in the data layer, and driving it through
// ReaderScreen would mean pumping a tree with an indeterminate progress
// indicator for no added coverage.

import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'package:novel/core/database/database.dart';
import 'package:novel/core/database/database_provider.dart';
import 'package:novel/core/plugins/plugin_filters_schema.dart';
import 'package:novel/core/plugins/plugin_providers.dart';
import 'package:novel/core/plugins/plugin_service.dart';
import 'package:novel/features/downloads/data/local_chapter_store.dart';
import 'package:novel/features/downloads/data/storage_location_service.dart';
import 'package:novel/features/reader/data/reader_notifier.dart';

void main() {
  late AppDatabase db;
  late Directory root;
  late int chapterId;

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    root = await Directory.systemTemp.createTemp('waraq_selfheal');
    final novelId = await db
        .into(db.novels)
        .insert(
          NovelsCompanion.insert(
            sourceId: 'src',
            url: 'https://example.test/novel',
            title: 'Test Novel',
          ),
        );
    chapterId = await db
        .into(db.chapters)
        .insert(
          ChaptersCompanion.insert(
            novelId: novelId,
            url: 'https://example.test/ch1',
            name: 'Chapter 1',
          ),
        );
  });

  tearDown(() async {
    await db.close();
    if (root.existsSync()) root.deleteSync(recursive: true);
  });

  ProviderContainer container() {
    final c = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        pluginServiceProvider.overrideWith((ref) async => _FakePlugins()),
        chapterStoreProvider.overrideWith(
          (ref) async => LocalChapterStore(root),
        ),
      ],
    );
    addTearDown(c.dispose);
    return c;
  }

  Future<void> markDownloaded(String localPath) => db
      .into(db.downloads)
      .insert(
        DownloadsCompanion.insert(
          chapterId: chapterId,
          status: 'done',
          localPath: Value(localPath),
        ),
      );

  test(
    'a vanished file drops the record and falls back to the source',
    () async {
      await markDownloaded(p.join(root.path, 'not-there.txt'));
      expect(await db.select(db.downloads).get(), hasLength(1));

      final state = await container().read(readerProvider(chapterId).future);

      // Still opens — falling back to the source is right, and always was.
      expect(state.paragraphs, ['From the source.']);
      // ...and the stale record is gone, so the icon corrects itself and a
      // re-download becomes possible again.
      expect(await db.select(db.downloads).get(), isEmpty);
    },
  );

  test('a healthy download is read from disk and NOT forgotten', () async {
    // The guard against over-correcting: a readable file must survive.
    final file = File(p.join(root.path, 'saved.txt'))
      ..writeAsStringSync('Saved prose.');
    await markDownloaded(file.path);

    final state = await container().read(readerProvider(chapterId).future);

    expect(state.paragraphs, ['Saved prose.']);
    expect(await db.select(db.downloads).get(), hasLength(1));
  });

  test('an in-flight download is never dropped by a read', () async {
    // A `queued` row has no file BY DEFINITION, so a missing file proves
    // nothing — dropping it would cancel work the user asked for.
    await db
        .into(db.downloads)
        .insert(
          DownloadsCompanion.insert(chapterId: chapterId, status: 'queued'),
        );

    await container().read(readerProvider(chapterId).future);

    expect(await db.select(db.downloads).get(), hasLength(1));
  });
}

class _FakePlugins implements PluginService {
  @override
  Future<Map<String, dynamic>> getChapter(String a, String b) async => const {
    'paragraphs': ['From the source.'],
  };

  @override
  Future<Map<String, dynamic>> getNovelDetails(String a, String b) async =>
      throw UnimplementedError();

  @override
  Future<List<Map<String, dynamic>>> getPopular(
    String a,
    int b, {
    Map<String, dynamic>? filters,
  }) async => throw UnimplementedError();

  @override
  Future<List<Map<String, dynamic>>> getLatest(
    String a,
    int b, {
    Map<String, dynamic>? filters,
  }) async => throw UnimplementedError();

  @override
  Future<List<Map<String, dynamic>>> search(
    String a,
    String b,
    int c, {
    Map<String, dynamic>? filters,
  }) async => throw UnimplementedError();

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
