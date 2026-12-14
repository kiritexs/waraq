// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// The reader notifier must keep accepting its own results after the
// provider has been invalidated.
//
// Riverpod 2's `ref.invalidate` runs `onDispose` and then calls `build`
// again on the SAME notifier instance. A `disposed` flag set from
// `onDispose` therefore stayed set for the rest of the session, and every
// later Retry, refresh and mark-as-read discarded its result — Retry left
// the reader on its loading state for good.

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:novel/core/database/database.dart';
import 'package:novel/core/database/database_provider.dart';
import 'package:novel/core/plugins/plugin_providers.dart';
import 'package:novel/core/plugins/plugin_service.dart';
import 'package:novel/features/reader/data/reader_notifier.dart';

/// Answers every fetch with a body naming which fetch it was, so a test
/// can tell a fresh result from a stale one.
class _CountingPlugins implements PluginService {
  int calls = 0;

  /// Chapter URLs whose fetch fails.
  final Set<String> failing = {};

  @override
  Future<Map<String, dynamic>> getChapter(String pluginId, String url) async {
    calls++;
    if (failing.contains(url)) throw Exception('source down');
    return {
      'paragraphs': ['fetch $calls'],
    };
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late AppDatabase db;
  late ProviderContainer container;
  late int chapterId;
  late int novelId;
  late _CountingPlugins plugins;

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    novelId = await db
        .into(db.novels)
        .insert(
          NovelsCompanion.insert(
            sourceId: 'test_plugin',
            url: 'https://example.test/novel',
            title: 'Novel',
            language: const Value('en'),
          ),
        );
    chapterId = await db
        .into(db.chapters)
        .insert(
          ChaptersCompanion.insert(
            novelId: novelId,
            url: 'https://example.test/novel/1',
            name: 'Chapter 1',
          ),
        );
    plugins = _CountingPlugins();
    container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        pluginServiceProvider.overrideWith((ref) async => plugins),
      ],
    );
  });
  tearDown(() async {
    container.dispose();
    await db.close();
  });

  test('a refresh after an invalidate still lands', () async {
    final provider = readerProvider(chapterId);
    final sub = container.listen(provider, (_, _) {});
    addTearDown(sub.close);
    await container.read(provider.future);

    // What cancelling or removing a download does to an open reader.
    container.invalidate(provider);
    expect((await container.read(provider.future)).paragraphs, ['fetch 2']);

    await container.read(provider.notifier).refresh();

    final state = container.read(provider);
    expect(
      state.isLoading,
      isFalse,
      reason: 'the refresh threw its own result away; Retry spins forever',
    );
    expect(state.requireValue.paragraphs, ['fetch 3']);
  });

  test('mark-as-read after an invalidate updates the screen', () async {
    final provider = readerProvider(chapterId);
    final sub = container.listen(provider, (_, _) {});
    addTearDown(sub.close);
    await container.read(provider.future);
    container.invalidate(provider);
    await container.read(provider.future);

    await container.read(provider.notifier).markAsRead();

    expect(container.read(provider).requireValue.chapter.isRead, isTrue);
  });

  group('memory', () {
    /// Seeds [n] more chapters and returns their ids.
    Future<List<int>> moreChapters(int n) async => [
      for (var i = 2; i < n + 2; i++)
        await db
            .into(db.chapters)
            .insert(
              ChaptersCompanion.insert(
                novelId: novelId,
                url: 'https://example.test/novel/$i',
                name: 'Chapter $i',
              ),
            ),
    ];

    /// Opens the reader on [id] and closes it again, the way prev/next
    /// does.
    Future<void> openAndLeave(int id) async {
      final sub = container.listen(readerProvider(id), (_, _) {});
      await container.read(readerProvider(id).future);
      sub.close();
      await container.pump();
    }

    test(
      'only the last $kReaderChaptersKept chapters stay in memory',
      () async {
        // Reading through a long novel used to keep every chapter opened
        // this session, each with several copies of its text and the
        // novel's whole chapter list, with no ceiling.
        final ids = [chapterId, ...await moreChapters(4)];
        for (final id in ids) {
          await openAndLeave(id);
        }

        final alive = [
          for (final id in ids) container.exists(readerProvider(id)),
        ];
        expect(alive, [false, false, true, true, true]);
      },
    );

    test('going back to a kept chapter does not fetch it again', () async {
      final next = (await moreChapters(1)).single;
      await openAndLeave(chapterId);
      await openAndLeave(next);
      final fetched = plugins.calls;

      await openAndLeave(chapterId);

      expect(plugins.calls, fetched);
    });

    test('a chapter that failed to load is not kept', () async {
      // Reopening it should try again, not replay the error from memory.
      plugins.failing.add('https://example.test/novel/1');
      final sub = container.listen(readerProvider(chapterId), (_, _) {});
      await expectLater(
        container.read(readerProvider(chapterId).future),
        throwsException,
      );
      sub.close();
      await container.pump();

      expect(container.exists(readerProvider(chapterId)), isFalse);
    });
  });
}
