// Source Detail screen — Phase 4.2 (revised).
//
// Reached via tapping a row on the Browse → Sources sub-tab. Two modes:
//
//   Browsing (default)
//     AppBar  — plugin name, search-icon action
//     TabBar  — Popular / Latest / Filter
//     Body    — the active tab's content
//
//   Searching (after the AppBar search icon is tapped)
//     AppBar  — TextField title + close action; tabs are hidden
//     Body    — empty hint until Enter, then search results
//
// Search commits **only on Enter** (`onSubmitted`) — the list does not
// re-render mid-typing. Same UX rule as the Extensions search filter.
//
// Filter tab is a Phase 5 placeholder — the per-plugin filters schema
// lands with the plugin-settings system (ARCHITECTURE.md §22).
//
// Error UX (per memory/feedback_error_ux.md — cache-aware degradation):
//   - First-load failure (no cached data) → inline `ErrorState` widget
//   - Refresh failure (cached data still visible) → snackbar with Retry
//   - LoadMore failure → snackbar with Retry
//   - Slow source (> 10 s on first load) → "still waiting…" snackbar

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/database/database.dart';
import '../../../core/plugins/plugin_providers.dart';
import '../../../core/theme/spacing.dart';
import '../../../core/utils/error_messages.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../widgets/app_snack_bar.dart';
import '../../../widgets/error_state.dart';
import '../../../widgets/network_aware_loader.dart';
import '../../../widgets/novel_card.dart';
import '../../library/data/library_providers.dart';
import '../../novel_details/data/novel_lookup_service.dart';
import '../data/source_list_notifier.dart';

/// One-shot lookup of a plugin by id — used to populate the AppBar title
/// without subscribing to the entire installed-plugins stream.
final _pluginByIdProvider = FutureProvider.family<PluginEntity?, String>((
  ref,
  id,
) async {
  final installer = ref.watch(pluginInstallerProvider);
  return installer.get(id);
});

class SourceDetailScreen extends ConsumerStatefulWidget {
  const SourceDetailScreen({super.key, required this.pluginId});

  final String pluginId;

  @override
  ConsumerState<SourceDetailScreen> createState() => _SourceDetailScreenState();
}

class _SourceDetailScreenState extends ConsumerState<SourceDetailScreen> {
  bool _searching = false;
  String _committedQuery = '';
  late final TextEditingController _searchController;
  late final FocusNode _searchFocusNode;

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController();
    _searchFocusNode = FocusNode();
    // Fire-and-forget plugin warmup. By the time the user taps a
    // novel card, the JsRuntime is hot, the host API is set up, and
    // the plugin source is parsed — so the first getNovelDetails
    // call doesn't pay the ~hundreds-of-ms cold-start cost on the
    // main isolate. Errors are swallowed; the real invocation will
    // surface them.
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final pluginService = await ref.read(pluginServiceProvider.future);
      if (!mounted) return;
      unawaited(pluginService.warmUp(widget.pluginId));
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  /// Refreshes the source list for whichever tab is currently active
  /// (Popular / Latest / Filter). In search mode, refreshes the
  /// committed-query results instead. The active tab index lives on
  /// the surrounding `DefaultTabController`, so the caller must pass
  /// its current index.
  Future<void> _refreshActiveTab(int tabIndex) async {
    final pluginId = widget.pluginId;
    final SourceListKey key;
    if (_searching && _committedQuery.isNotEmpty) {
      key = (
        pluginId: pluginId,
        kind: SourceListKind.search,
        query: _committedQuery,
      );
    } else {
      // Tab order matches the TabBar above: 0=Popular, 1=Latest,
      // 2=Filter (placeholder — no provider).
      final kind = tabIndex == 1
          ? SourceListKind.latest
          : SourceListKind.popular;
      key = (pluginId: pluginId, kind: kind, query: null);
    }
    await ref.read(sourceListProvider(key).notifier).refresh();
  }

  void _openSearch() {
    setState(() => _searching = true);
    // Focus on the next frame so the keyboard opens immediately.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _searchFocusNode.requestFocus();
    });
  }

  void _closeSearch() {
    _searchFocusNode.unfocus();
    _searchController.clear();
    setState(() {
      _searching = false;
      _committedQuery = '';
    });
  }

  void _onSubmitted(String value) {
    setState(() => _committedQuery = value.trim());
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return _searching ? _buildSearching(t) : _buildBrowsing(t);
  }

  Widget _buildSearching(AppLocalizations t) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.close),
          tooltip: t.sourceDetailDismiss,
          onPressed: _closeSearch,
        ),
        title: TextField(
          controller: _searchController,
          focusNode: _searchFocusNode,
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            hintText: t.sourceDetailSearchHint,
            border: InputBorder.none,
          ),
          onSubmitted: _onSubmitted,
        ),
      ),
      body: _committedQuery.isEmpty
          ? EmptyState(message: t.sourceDetailSearchEmpty, icon: Icons.search)
          : _SourceListView(
              key: ValueKey('search:$_committedQuery'),
              keyArg: (
                pluginId: widget.pluginId,
                kind: SourceListKind.search,
                query: _committedQuery,
              ),
            ),
    );
  }

  Widget _buildBrowsing(AppLocalizations t) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: _PluginNameTitle(pluginId: widget.pluginId),
          actions: [
            IconButton(
              icon: const Icon(Icons.search),
              tooltip: t.sourceDetailSearch,
              onPressed: _openSearch,
            ),
            // Refresh — same effect as the RefreshIndicator below.
            // Discoverable on desktop where the pull-to-refresh
            // gesture is awkward with a mouse. Builder gets us the
            // `DefaultTabController` inherited so we can hand the
            // current index to `_refreshActiveTab`.
            Builder(
              builder: (innerCtx) => IconButton(
                icon: const Icon(Icons.refresh),
                tooltip: t.updatesRefreshing,
                onPressed: () =>
                    _refreshActiveTab(DefaultTabController.of(innerCtx).index),
              ),
            ),
          ],
          bottom: TabBar(
            tabs: [
              Tab(text: t.sourceDetailPopular),
              Tab(text: t.sourceDetailLatest),
              Tab(text: t.sourceDetailFilter),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _SourceListView(
              keyArg: (
                pluginId: widget.pluginId,
                kind: SourceListKind.popular,
                query: null,
              ),
            ),
            _SourceListView(
              keyArg: (
                pluginId: widget.pluginId,
                kind: SourceListKind.latest,
                query: null,
              ),
            ),
            const _FilterTab(),
          ],
        ),
      ),
    );
  }
}

class _PluginNameTitle extends ConsumerWidget {
  const _PluginNameTitle({required this.pluginId});

  final String pluginId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pluginAsync = ref.watch(_pluginByIdProvider(pluginId));
    return pluginAsync.maybeWhen(
      data: (p) => Text(p?.name ?? pluginId),
      orElse: () => Text(pluginId),
    );
  }
}

// ─── List view (shared by Popular / Latest / Search results) ─────────

class _SourceListView extends ConsumerStatefulWidget {
  const _SourceListView({super.key, required this.keyArg});

  final SourceListKey keyArg;

  @override
  ConsumerState<_SourceListView> createState() => _SourceListViewState();
}

class _SourceListViewState extends ConsumerState<_SourceListView>
    with AutomaticKeepAliveClientMixin {
  final _scrollController = ScrollController();
  Timer? _slowSourceTimer;
  bool _slowNoticeShown = false;
  bool _loadMoreInFlight = false;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    _scheduleSlowNotice();
  }

  @override
  void didUpdateWidget(_SourceListView old) {
    super.didUpdateWidget(old);
    if (old.keyArg != widget.keyArg) {
      _slowSourceTimer?.cancel();
      _slowNoticeShown = false;
      _loadMoreInFlight = false;
      _scheduleSlowNotice();
    }
  }

  @override
  void dispose() {
    _slowSourceTimer?.cancel();
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _scheduleSlowNotice() {
    _slowSourceTimer = Timer(const Duration(seconds: 10), () {
      if (!mounted || _slowNoticeShown) return;
      final state = ref.read(sourceListProvider(widget.keyArg));
      if (state.isLoading && state.valueOrNull == null) {
        _slowNoticeShown = true;
        final t = AppLocalizations.of(context);
        ScaffoldMessenger.of(context).showOnlySnackBar(
          SnackBar(
            content: Text(t.sourceDetailSlowSource),
            duration: const Duration(seconds: 5),
          ),
        );
      }
    });
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final pos = _scrollController.position;
    if (pos.pixels >= pos.maxScrollExtent - 400) {
      _maybeLoadMore();
    }
  }

  Future<void> _maybeLoadMore() async {
    // May fire from a SnackBar "Retry" action that outlives this view
    // (the messenger persists across route changes) — guard ref/setState.
    if (!mounted) return;
    final notifier = ref.read(sourceListProvider(widget.keyArg).notifier);
    if (_loadMoreInFlight || notifier.isLoadingMore || !notifier.hasMore) {
      return;
    }
    setState(() => _loadMoreInFlight = true);
    try {
      await notifier.loadMore();
    } catch (e) {
      if (!mounted) return;
      final t = AppLocalizations.of(context);
      ScaffoldMessenger.of(context).showOnlySnackBar(
        SnackBar(
          content: Text(
            connectionErrorMessage(context, e) ?? t.sourceDetailLoadMoreFailed,
          ),
          action: SnackBarAction(
            label: t.sourceDetailRetry,
            onPressed: _maybeLoadMore,
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _loadMoreInFlight = false);
    }
  }

  Future<void> _refresh() async {
    if (!mounted) return; // may fire from a persisted SnackBar action
    await ref.read(sourceListProvider(widget.keyArg).notifier).refresh();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final t = AppLocalizations.of(context);
    final asyncList = ref.watch(sourceListProvider(widget.keyArg));

    // Cache-aware degradation: when refresh fails AND we have prior
    // data, surface a snackbar and let the data render. Connection
    // errors take priority over the generic refresh message so the
    // user sees what actually went wrong.
    //
    // `!next.isLoading` is load-bearing — see novel_details for the
    // full rationale (Riverpod's loading-from-error state still
    // reports `hasError`, so without this guard tapping Retry fires
    // TWO snackbars). `showOnlySnackBar` replaces queued bars so
    // rapid retries don't pile a string of identical toasts.
    ref.listen<AsyncValue<List<NovelCardItem>>>(
      sourceListProvider(widget.keyArg),
      (prev, next) {
        if (next.hasError && next.valueOrNull != null && !next.isLoading) {
          ScaffoldMessenger.maybeOf(context)?.showOnlySnackBar(
            SnackBar(
              content: Text(
                connectionErrorMessage(context, next.error) ??
                    t.sourceDetailRefreshFailed,
              ),
              action: SnackBarAction(
                label: t.sourceDetailRetry,
                onPressed: _refresh,
              ),
            ),
          );
        }
      },
    );

    final cached = asyncList.valueOrNull;

    // No cached data → LOADING wins over error so tapping the inline
    // ErrorState's Retry visibly switches to the NetworkAwareLoader
    // (+ "Retrying…" caption) instead of the user staring at the same
    // error screen while the retry runs silently — see novel_details
    // for the full rationale (`AsyncLoading.copyWithPrevious(AsyncError)`
    // preserves `hasError == true`, so this ordering is load-bearing).
    if (cached == null) {
      if (asyncList.isLoading) {
        return const NetworkAwareLoader();
      }
      if (asyncList.hasError) {
        return ErrorState(
          message:
              connectionErrorMessage(context, asyncList.error) ??
              t.sourceDetailLoadFailed,
          details: asyncList.error.toString(),
          retryLabel: t.sourceDetailRetry,
          onRetry: _refresh,
        );
      }
      return const NetworkAwareLoader();
    }

    // Have data (possibly stale, possibly fresh) → render grid.
    if (cached.isEmpty) {
      return EmptyState(message: t.sourceDetailEmptyResults);
    }

    return _NovelGrid(
      items: cached,
      scrollController: _scrollController,
      onRefresh: _refresh,
      showTrailingLoader: _loadMoreInFlight,
      sourceId: widget.keyArg.pluginId,
    );
  }
}

class _NovelGrid extends ConsumerWidget {
  const _NovelGrid({
    required this.items,
    required this.scrollController,
    required this.onRefresh,
    required this.showTrailingLoader,
    required this.sourceId,
  });

  final List<NovelCardItem> items;
  final ScrollController scrollController;
  final Future<void> Function() onRefresh;
  final bool showTrailingLoader;
  final String sourceId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final libraryUrls =
        ref.watch(inLibraryNovelUrlsProvider(sourceId)).valueOrNull ??
        const <String>{};
    return RefreshIndicator(
      onRefresh: onRefresh,
      child: CustomScrollView(
        controller: scrollController,
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            sliver: SliverGrid(
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 160,
                mainAxisSpacing: AppSpacing.md,
                crossAxisSpacing: AppSpacing.md,
                childAspectRatio: 0.55,
              ),
              delegate: SliverChildBuilderDelegate((ctx, i) {
                final item = items[i];
                return NovelCard(
                  title: item.title,
                  coverUrl: item.coverUrl,
                  inLibrary: libraryUrls.contains(item.url),
                  onTap: () => _openDetails(ctx, ref, item),
                );
              }, childCount: items.length),
            ),
          ),
          if (showTrailingLoader)
            const SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: AppSpacing.lg),
                child: NetworkAwareLoader(),
              ),
            ),
        ],
      ),
    );
  }

  /// findOrCreate a `novels` row, then push the full-screen Novel Details
  /// route with the resulting stable int id. See `NovelLookupService`
  /// for the Tachiyomi-style pre-save rationale.
  Future<void> _openDetails(
    BuildContext context,
    WidgetRef ref,
    NovelCardItem item,
  ) async {
    final lookup = ref.read(novelLookupServiceProvider);
    final id = await lookup.findOrCreate(
      sourceId: sourceId,
      url: item.url,
      title: item.title,
      coverUrl: item.coverUrl,
    );
    if (!context.mounted) return;
    context.push('/novel/$id');
  }
}

// ─── Filter tab (Phase 5 placeholder) ─────────────────────────────────

class _FilterTab extends StatelessWidget {
  const _FilterTab();

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.tune_outlined, size: 64, color: scheme.outline),
            const SizedBox(height: AppSpacing.lg),
            Text(
              t.sourceDetailFilterEmpty,
              style: Theme.of(context).textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              t.sourceDetailFilterPhaseHint,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
