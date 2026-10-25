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

  @override
  Future<Map<String, dynamic>> getChapter(String pluginId, String url) async {
    calls++;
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

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    final novelId = await db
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
    final plugins = _CountingPlugins();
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
}
