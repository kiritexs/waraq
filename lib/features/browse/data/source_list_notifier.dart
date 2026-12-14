// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Paginated AsyncNotifier for one source's Popular / Latest / Search list.
//
// Family arg is a record `(pluginId, kind, query?)`. Riverpod creates a
// separate notifier instance per unique arg, so popular / latest /
// search-for-X are independent providers. Memory: notifiers auto-dispose
// when no widget watches them — switching tabs frees the others.
//
// Pagination contract:
//   - `build(arg)` fetches page 1, sets _nextPage = 2, hasMore = items.isNotEmpty.
//   - `loadMore()` appends the next page via `state = AsyncData([...prev, ...more])`.
//     Guarded by `_isLoadingMore` so concurrent scroll events don't double-fetch.
//   - Novels already on screen are dropped from a new page (by URL). A
//     "latest" list shifts as novels are posted between two page fetches,
//     and some sources reshuffle "popular" between requests, so pages
//     overlap; without this the grid showed the same novel twice. A page
//     that adds NOTHING new ends paging — a source that ignores the page
//     number returns page 1 for ever, and infinite scroll would keep
//     requesting it while the list never grew.
//   - `refresh()` re-fetches page 1, preserving the previous list via
//     `copyWithPrevious(state)` so the UI keeps showing data while loading.
//
// Error UX:
//   - First-load failure → state becomes AsyncError, no previous data →
//     screen renders inline ErrorState.
//   - Refresh failure → state is AsyncError but `valueOrNull` still
//     returns the cached list → screen keeps rendering it + fires
//     a toast with Retry.
//   - LoadMore failure → state stays as AsyncData(previousList), the
//     exception bubbles out of loadMore() → caller fires a toast.

import 'dart:async';

import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/plugins/plugin_providers.dart';

/// Typed item shape produced from `PluginService.getPopular/Latest/search`.
typedef NovelCardItem = ({String url, String title, String? coverUrl});

/// Which list to fetch.
enum SourceListKind { popular, latest, search }

/// Family arg. `query` is required for [SourceListKind.search] and
/// must be `null` for popular / latest. `filtersJson` is a canonical
/// JSON string of the user's source-filter values (null = no filters);
/// it's part of the key so changing filters spins up a fresh, re-fetching
/// notifier. Records give value equality so identical args dedup — using
/// a JSON STRING (not a Map, which lacks value `==`) keeps that working.
typedef SourceListKey = ({
  String pluginId,
  SourceListKind kind,
  String? query,
  String? filtersJson,
});

/// How long a source's browsed list outlives its screen.
const Duration kSourceListKeep = Duration(minutes: 5);

class SourceListNotifier
    extends AutoDisposeFamilyAsyncNotifier<List<NovelCardItem>, SourceListKey> {
  int _nextPage = 1;
  bool _hasMore = true;
  bool _isLoadingMore = false;

  // Set when the provider auto-disposes (tab/source left). Guards
  // post-`await` `state =` (Riverpod 2.6 has no `ref.mounted` here).
  bool _disposed = false;

  /// In-flight guard for [refresh]. The cache-aware toast's Retry +
  /// the AppBar refresh icon + pull-to-refresh would otherwise race two
  /// page-1 fetches whose results overwrite each other.
  bool _refreshing = false;

  /// True while pagination is in flight. Screens read this to render a
  /// trailing spinner without triggering a second loadMore.
  bool get isLoadingMore => _isLoadingMore;

  /// False once an empty page comes back — caller stops requesting more.
  bool get hasMore => _hasMore;

  /// Holds the list [kSourceListKeep] past its last listener, then lets
  /// it go. Re-armed each time something listens again.
  void _keepForAWhile() {
    final link = ref.keepAlive();
    Timer? release;
    ref.onCancel(() => release = Timer(kSourceListKeep, link.close));
    ref.onResume(() => release?.cancel());
    ref.onDispose(() => release?.cancel());
  }

  @override
  Future<List<NovelCardItem>> build(SourceListKey arg) async {
    ref.onDispose(() => _disposed = true);
    _keepForAWhile();
    _nextPage = 1;
    _hasMore = true;
    _isLoadingMore = false;
    final items = _unique(await _fetchPage(arg, 1));
    _nextPage = 2;
    _hasMore = items.isNotEmpty;
    return items;
  }

  Future<void> loadMore() async {
    if (_isLoadingMore || !_hasMore) return;
    final current = state.valueOrNull;
    if (current == null) return;
    _isLoadingMore = true;
    try {
      final more = await _fetchPage(arg, _nextPage);
      if (_disposed) return;
      _nextPage++;
      final fresh = _unique(more, already: current);
      _hasMore = fresh.isNotEmpty;
      state = AsyncData<List<NovelCardItem>>([...current, ...fresh]);
    } finally {
      _isLoadingMore = false;
    }
  }

  /// Pull-to-refresh / explicit retry. Preserves previous data through
  /// the loading transition so the UI stays populated. Guarded by
  /// [_refreshing] — a second call while one is in flight is a no-op.
  Future<void> refresh() async {
    if (_refreshing) return;
    _refreshing = true;
    state = const AsyncLoading<List<NovelCardItem>>().copyWithPrevious(state);
    try {
      final items = _unique(await _fetchPage(arg, 1));
      if (_disposed) return;
      _nextPage = 2;
      _hasMore = items.isNotEmpty;
      state = AsyncData<List<NovelCardItem>>(items);
    } catch (e, st) {
      if (_disposed) return;
      state = AsyncError<List<NovelCardItem>>(e, st).copyWithPrevious(state);
    } finally {
      _refreshing = false;
    }
  }

  /// [items] without any novel already in [already] or earlier in
  /// [items] itself, keyed by URL — the identity the library uses too.
  static List<NovelCardItem> _unique(
    List<NovelCardItem> items, {
    List<NovelCardItem> already = const [],
  }) {
    final seen = {for (final n in already) n.url};
    return [
      for (final n in items)
        if (seen.add(n.url)) n,
    ];
  }

  Future<List<NovelCardItem>> _fetchPage(SourceListKey key, int page) async {
    final service = await ref.read(pluginServiceProvider.future);
    final filters = _decodeFilters(key.filtersJson);
    final List<Map<String, dynamic>> raw = switch (key.kind) {
      SourceListKind.popular => await service.getPopular(
        key.pluginId,
        page,
        filters: filters,
      ),
      SourceListKind.latest => await service.getLatest(
        key.pluginId,
        page,
        filters: filters,
      ),
      SourceListKind.search => await service.search(
        key.pluginId,
        key.query ?? '',
        page,
        filters: filters,
      ),
    };
    return raw
        .map(
          (m) => (
            url: (m['url'] as String?) ?? '',
            title: (m['title'] as String?) ?? '',
            coverUrl: m['coverUrl'] as String?,
          ),
        )
        .toList();
  }
}

// Kept while the source is open — opening a novel and coming back keeps
// the pages already scrolled — and for [kSourceListKeep] after the source
// screen closes, so a quick back-and-forth doesn't refetch. Then dropped:
// it used to live for the whole session, so a source showed the same old
// results hours later, until a restart or a manual refresh (Mihon reloads
// a source each time it is opened).
final sourceListProvider = AsyncNotifierProvider.autoDispose
    .family<SourceListNotifier, List<NovelCardItem>, SourceListKey>(
      SourceListNotifier.new,
    );

/// Decodes the canonical filters JSON (built by the Filter tab) back into
/// the `{ key: value }` map the plugin receives. Null / empty / malformed
/// → null (no filters).
Map<String, dynamic>? _decodeFilters(String? json) {
  if (json == null || json.isEmpty) return null;
  try {
    final decoded = jsonDecode(json);
    if (decoded is Map) return Map<String, dynamic>.from(decoded);
  } catch (_) {
    // Malformed key → behave as no-filter rather than crashing the fetch.
  }
  return null;
}
