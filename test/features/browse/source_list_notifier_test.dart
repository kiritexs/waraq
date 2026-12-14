// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// A source's browse pages overlap: a "latest" list shifts as novels are
// posted between two page fetches, and some sources reshuffle "popular"
// on every request. The grid must not show the same novel twice, and a
// source that ignores the page number must not page for ever.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:novel/core/plugins/plugin_providers.dart';
import 'package:novel/core/plugins/plugin_service.dart';
import 'package:novel/features/browse/data/source_list_notifier.dart';

/// Serves fixed pages of novel URLs for "popular".
class _PagedPlugins implements PluginService {
  _PagedPlugins(this.pages);

  final Map<int, List<String>> pages;
  final List<int> requested = [];

  @override
  Future<List<Map<String, dynamic>>> getPopular(
    String pluginId,
    int page, {
    Map<String, dynamic>? filters,
  }) async {
    requested.add(page);
    return [
      for (final url in pages[page] ?? const <String>[])
        {'url': url, 'title': url},
    ];
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

const SourceListKey _key = (
  pluginId: 'src',
  kind: SourceListKind.popular,
  query: null,
  filtersJson: null,
);

void main() {
  late _PagedPlugins plugins;
  late ProviderContainer container;

  void serve(Map<int, List<String>> pages) {
    plugins = _PagedPlugins(pages);
    container = ProviderContainer(
      overrides: [pluginServiceProvider.overrideWith((ref) async => plugins)],
    );
    addTearDown(container.dispose);
  }

  List<String> urls() => container
      .read(sourceListProvider(_key))
      .requireValue
      .map((n) => n.url)
      .toList();

  test(
    'a novel already on screen is not added again by the next page',
    () async {
      serve({
        1: ['a', 'b', 'c'],
        2: ['c', 'd', 'e'],
      });
      await container.read(sourceListProvider(_key).future);

      await container.read(sourceListProvider(_key).notifier).loadMore();

      expect(urls(), ['a', 'b', 'c', 'd', 'e']);
      expect(container.read(sourceListProvider(_key).notifier).hasMore, isTrue);
    },
  );

  test('a page with nothing new ends paging', () async {
    // A source that ignores the page number serves page 1 for every page.
    // Infinite scroll would otherwise request it for ever while the list
    // never grew.
    serve({
      1: ['a', 'b'],
      2: ['a', 'b'],
      3: ['a', 'b'],
    });
    await container.read(sourceListProvider(_key).future);
    final notifier = container.read(sourceListProvider(_key).notifier);

    await notifier.loadMore();
    await notifier.loadMore();

    expect(urls(), ['a', 'b']);
    expect(notifier.hasMore, isFalse);
    expect(plugins.requested, [
      1,
      2,
    ], reason: 'it kept asking after a dead page');
  });

  test('duplicates within one page are dropped too', () async {
    serve({
      1: ['a', 'a', 'b'],
    });

    await container.read(sourceListProvider(_key).future);

    expect(urls(), ['a', 'b']);
  });
}
