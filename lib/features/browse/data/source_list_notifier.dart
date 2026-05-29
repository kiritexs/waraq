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
//   - `refresh()` re-fetches page 1, preserving the previous list via
//     `copyWithPrevious(state)` so the UI keeps showing data while loading.
//
// Error UX (per memory/feedback_error_ux.md):
//   - First-load failure → state becomes AsyncError, no previous data →
//     screen renders inline ErrorState.
//   - Refresh failure → state is AsyncError but `valueOrNull` still
//     returns the cached list → screen keeps rendering it + fires
//     a snackbar with Retry.
//   - LoadMore failure → state stays as AsyncData(previousList), the
//     exception bubbles out of loadMore() → caller fires a snackbar.

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/plugins/plugin_providers.dart';

/// Typed item shape produced from `PluginService.getPopular/Latest/search`.
/// Matches `ARCHITECTURE.md §20.4`.
typedef NovelCardItem = ({String url, String title, String? coverUrl});

/// Which list to fetch.
enum SourceListKind { popular, latest, search }

/// Family arg. `query` is required for [SourceListKind.search] and
/// must be `null` for popular / latest. Records give value equality
/// so two requests with identical args dedup automatically.
typedef SourceListKey = ({String pluginId, SourceListKind kind, String? query});

class SourceListNotifier
    extends FamilyAsyncNotifier<List<NovelCardItem>, SourceListKey> {
  int _nextPage = 1;
  bool _hasMore = true;
  bool _isLoadingMore = false;

  // Set when the provider auto-disposes (tab/source left). Guards
  // post-`await` `state =` (Riverpod 2.6 has no `ref.mounted` here).
  bool _disposed = false;

  /// True while pagination is in flight. Screens read this to render a
  /// trailing spinner without triggering a second loadMore.
  bool get isLoadingMore => _isLoadingMore;

  /// False once an empty page comes back — caller stops requesting more.
  bool get hasMore => _hasMore;

  @override
  Future<List<NovelCardItem>> build(SourceListKey arg) async {
    ref.onDispose(() => _disposed = true);
    _nextPage = 1;
    _hasMore = true;
    _isLoadingMore = false;
    final items = await _fetchPage(arg, 1);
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
      _hasMore = more.isNotEmpty;
      state = AsyncData<List<NovelCardItem>>([...current, ...more]);
    } finally {
      _isLoadingMore = false;
    }
  }

  /// Pull-to-refresh / explicit retry. Preserves previous data through
  /// the loading transition so the UI stays populated.
  Future<void> refresh() async {
    state = const AsyncLoading<List<NovelCardItem>>().copyWithPrevious(state);
    try {
      final items = await _fetchPage(arg, 1);
      if (_disposed) return;
      _nextPage = 2;
      _hasMore = items.isNotEmpty;
      state = AsyncData<List<NovelCardItem>>(items);
    } catch (e, st) {
      if (_disposed) return;
      state = AsyncError<List<NovelCardItem>>(e, st).copyWithPrevious(state);
    }
  }

  Future<List<NovelCardItem>> _fetchPage(SourceListKey key, int page) async {
    final service = await ref.read(pluginServiceProvider.future);
    final List<Map<String, dynamic>> raw = switch (key.kind) {
      SourceListKind.popular => await service.getPopular(key.pluginId, page),
      SourceListKind.latest => await service.getLatest(key.pluginId, page),
      SourceListKind.search => await service.search(
        key.pluginId,
        key.query ?? '',
        page,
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

// NOT autoDispose — paginated browse results (and the pages already
// scrolled) are cached so returning to a source doesn't refetch page 1
// and lose scroll position.
final sourceListProvider =
    AsyncNotifierProvider.family<
      SourceListNotifier,
      List<NovelCardItem>,
      SourceListKey
    >(SourceListNotifier.new);
