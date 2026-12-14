// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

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
// lands with the plugin-settings system.
//
// Error UX (cache-aware degradation):
//   - First-load failure (no cached data) → inline `ErrorState` widget
//   - Refresh failure (cached data still visible) → toast with Retry
//   - LoadMore failure → toast with Retry
//   - Slow source (> 10 s on first load) → "still waiting…" toast

import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/settings/app_settings_service.dart';
import '../../../core/database/database.dart';
import '../../../core/plugins/plugin_filters_schema.dart';
import '../../../core/plugins/plugin_providers.dart';
import '../../../core/theme/spacing.dart';
import '../../../core/utils/error_messages.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../widgets/app_toast.dart';
import '../../../widgets/auto_direction_input.dart';
import '../../../widgets/error_state.dart';
import '../../../widgets/network_aware_loader.dart';
import '../../../widgets/novel_card.dart';
import '../../../widgets/plugin_error_toast.dart';
import '../../cloudflare/ui/cloudflare_error_state.dart';
import '../../library/data/library_providers.dart';
import '../../novel_details/data/novel_lookup_service.dart';
import '../../webview/ui/site_webview_screen.dart';
import '../data/source_list_notifier.dart';
import '../../../widgets/adaptive/adaptive.dart';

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
  const SourceDetailScreen({
    super.key,
    required this.pluginId,
    this.initialQuery,
  });

  final String pluginId;

  /// Opens straight into search with this query, committed — how global
  /// search's source header hands its query over, as in Mihon.
  final String? initialQuery;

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
    final initial = (widget.initialQuery ?? '').trim();
    _searchController = TextEditingController(text: initial);
    _searchFocusNode = FocusNode();
    if (initial.isNotEmpty) {
      _searching = true;
      _committedQuery = initial;
    }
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

  /// Opens the source's site in an in-app WebView (the LNReader-style globe
  /// action) so the user can sign in or clear a check. Any cookies the host
  /// sets are captured into the shared jar, so the source is authenticated
  /// afterward — global, no per-source code. On desktop without an in-app
  /// WebView it opens the system browser instead.
  Future<void> _openInWebView() async {
    final t = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.maybeOf(context);
    final service = await ref.read(pluginServiceProvider.future);
    if (!mounted) return;
    final base = await service.getBaseUrl(widget.pluginId);
    final uri = (base != null && base.isNotEmpty) ? Uri.tryParse(base) : null;
    if (!mounted) return;
    if (uri == null) {
      messenger?.showErrorToast(t.sourceWebViewUnavailable);
      return;
    }
    final saved = await openSiteWebView(context, uri);
    if (!mounted) return;
    if (saved == true) {
      messenger?.showInfoToast(t.sourceWebViewSignedIn);
    }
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
        filtersJson: null,
      );
    } else {
      // Tab order: 0=Popular, 1=Latest, 2=Filter. The Filter tab owns its
      // own refresh (its results key carries the live filter values), so
      // the AppBar refresh is a no-op there.
      if (tabIndex == 2) return;
      final kind = tabIndex == 1
          ? SourceListKind.latest
          : SourceListKind.popular;
      key = (pluginId: pluginId, kind: kind, query: null, filtersJson: null);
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
        title: AutoDirectionInput(
          controller: _searchController,
          builder: (context, dir) => TextField(
            controller: _searchController,
            focusNode: _searchFocusNode,
            textDirection: dir,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: t.sourceDetailSearchHint,
              border: InputBorder.none,
            ),
            onSubmitted: _onSubmitted,
          ),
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
                filtersJson: null,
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
              icon: const Icon(Icons.public),
              tooltip: t.sourceWebViewOpen,
              onPressed: _openInWebView,
            ),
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
                filtersJson: null,
              ),
            ),
            _SourceListView(
              keyArg: (
                pluginId: widget.pluginId,
                kind: SourceListKind.latest,
                query: null,
                filtersJson: null,
              ),
            ),
            _FilterTab(pluginId: widget.pluginId),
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
    with AutomaticKeepAliveClientMixin, PluginErrorToastMixin<_SourceListView> {
  final _scrollController = ScrollController();
  Timer? _slowSourceTimer;
  bool _slowNoticeShown = false;
  bool _loadMoreInFlight = false;

  /// The last page failed; filling the screen waits for the user.
  bool _fillFailed = false;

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
        // An info toast (NOT an error one) — this is an informational
        // hint, not an error.
        ScaffoldMessenger.of(context).showInfoToast(t.sourceDetailSlowSource);
      }
    });
  }

  /// Loads the next page while the list does not fill the screen. More
  /// pages load as the user scrolls near the end — but a wide window shows
  /// a whole page of 12 without any scrolling, so the next page never
  /// came until the window was narrowed and scrolled. Runs after every
  /// build with data, so it keeps going until the screen is filled (or
  /// the source has no more), and again when the window grows.
  void _fillIfShort() {
    if (!mounted || _fillFailed || !_scrollController.hasClients) return;
    final pos = _scrollController.position;
    if (pos.maxScrollExtent <= 400) _maybeLoadMore();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final pos = _scrollController.position;
    if (pos.pixels >= pos.maxScrollExtent - 400) {
      _maybeLoadMore();
    }
  }

  Future<void> _maybeLoadMore() async {
    // May fire from a toast "Retry" action that outlives this view
    // (the messenger persists across route changes) — guard ref/setState.
    if (!mounted) return;
    final notifier = ref.read(sourceListProvider(widget.keyArg).notifier);
    if (_loadMoreInFlight || notifier.isLoadingMore || !notifier.hasMore) {
      return;
    }
    setState(() => _loadMoreInFlight = true);
    try {
      await notifier.loadMore();
      _fillFailed = false;
    } catch (e) {
      if (!mounted) return;
      // Auto-filling stops here: it runs after every build, so a failing
      // page would be asked for again and again. Retry or a scroll resumes.
      _fillFailed = true;
      final t = AppLocalizations.of(context);
      ScaffoldMessenger.of(context).showErrorToast(
        connectionErrorMessage(context, e) ?? t.sourceDetailLoadMoreFailed,
        actionLabel: t.sourceDetailRetry,
        onAction: _maybeLoadMore,
      );
    } finally {
      if (mounted) setState(() => _loadMoreInFlight = false);
    }
  }

  Future<void> _refresh() async {
    if (!mounted) return; // may fire from a persisted toast action
    await ref.read(sourceListProvider(widget.keyArg).notifier).refresh();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final t = AppLocalizations.of(context);
    final asyncList = ref.watch(sourceListProvider(widget.keyArg));

    // Broken plugin (threw / bad shape) → persistent Disable-source
    // banner, regardless of cache. Excludes network + Cloudflare.
    maybeShowPluginErrorToast(asyncList);

    // Cache-aware degradation: when refresh fails AND we have prior
    // data, surface a toast and let the data render. Connection
    // errors take priority over the generic refresh message so the
    // user sees what actually went wrong. Plugin failures are skipped
    // here — the banner above owns that case.
    //
    // `!next.isLoading` is load-bearing — see novel_details for the
    // full rationale (Riverpod's loading-from-error state still
    // reports `hasError`, so without this guard tapping Retry fires
    // TWO toasts). Toasts dedupe identical messages so
    // rapid retries don't pile a string of identical toasts.
    ref.listen<AsyncValue<List<NovelCardItem>>>(
      sourceListProvider(widget.keyArg),
      (prev, next) {
        if (next.hasError &&
            next.valueOrNull != null &&
            !next.isLoading &&
            !isDisableablePluginError(next.error)) {
          ScaffoldMessenger.maybeOf(context)?.showErrorToast(
            connectionErrorMessage(context, next.error) ??
                t.sourceDetailRefreshFailed,
            actionLabel: t.sourceDetailRetry,
            onAction: _refresh,
          );
        }
      },
    );

    final cached = asyncList.valueOrNull;
    if (cached != null && !asyncList.isLoading) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _fillIfShort());
    }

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
        // Cloudflare gets a dedicated solve affordance, not a plain
        // Retry (retrying without clearance just re-challenges).
        final cfUrl = cloudflareUrlFromError(asyncList.error);
        if (cfUrl != null) {
          return CloudflareErrorState(url: cfUrl, onSolved: _refresh);
        }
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
    final hideInLibrary =
        ref.watch(hideInLibraryResultsProvider).valueOrNull ?? false;
    // Filtered here rather than in the notifier so paging, caching and
    // the "slow source" notice all keep working on the FULL result set —
    // hiding a few cards must not look like a source returning less.
    final items = hideInLibrary
        ? [
            for (final i in this.items)
              if (!libraryUrls.contains(i.url)) i,
          ]
        : this.items;
    return RefreshIndicator.adaptive(
      onRefresh: onRefresh,
      child: CustomScrollView(
        controller: scrollController,
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            sliver: SliverGrid(
              gridDelegate: NovelGridDelegate.of(context),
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

// ─── Filter tab (source search filters) ──────────

class _FilterTab extends ConsumerStatefulWidget {
  const _FilterTab({required this.pluginId});

  final String pluginId;

  @override
  ConsumerState<_FilterTab> createState() => _FilterTabState();
}

class _FilterTabState extends ConsumerState<_FilterTab> {
  // Applied filter values + their canonical JSON. `null` = nothing applied
  // yet, so the results match the plain Popular tab (no filters argument).
  // Editing happens in a modal sheet on a copy; only "Apply" commits here,
  // which re-keys the results `_SourceListView` and triggers a fresh fetch.
  Map<String, dynamic>? _values;
  String? _filtersJson;

  Map<String, dynamic> _defaultsFor(List<FilterSchema> schema) => {
    for (final s in schema) s.key: s.initialValue(),
  };

  Future<void> _openSheet(List<FilterSchema> schema) async {
    final current = _values ?? _defaultsFor(schema);
    final result = await showModalBottomSheet<_FilterResult>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _FilterSheetBody(schema: schema, initial: current),
    );
    if (result == null || !mounted) return;
    setState(() {
      if (result.reset) {
        _values = null;
        _filtersJson = null;
      } else {
        _values = result.values;
        _filtersJson = _encodeFilters(result.values);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final filtersAsync = ref.watch(pluginFiltersProvider(widget.pluginId));
    return filtersAsync.when(
      loading: () => const Center(
        child: Padding(
          padding: EdgeInsets.all(AppSpacing.xl),
          child: AdaptiveProgressIndicator(),
        ),
      ),
      error: (_, _) => _FilterEmpty(),
      data: (schema) {
        if (schema.isEmpty) return _FilterEmpty();
        final active = _filtersJson != null;
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(AppSpacing.sm),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.tune),
                      label: Text(t.sourceDetailFilterButton),
                      style: active
                          ? OutlinedButton.styleFrom(
                              foregroundColor: scheme.primary,
                              side: BorderSide(color: scheme.primary),
                            )
                          : null,
                      onPressed: () => _openSheet(schema),
                    ),
                  ),
                  if (active) ...[
                    const SizedBox(width: AppSpacing.sm),
                    IconButton(
                      tooltip: t.libraryFilterReset,
                      icon: const Icon(Icons.clear),
                      onPressed: () => setState(() {
                        _values = null;
                        _filtersJson = null;
                      }),
                    ),
                  ],
                ],
              ),
            ),
            Expanded(
              // Re-key on the applied filters so the list rebuilds + the
              // notifier (keyed by filtersJson) fetches page 1 afresh.
              child: _SourceListView(
                key: ValueKey('filter:${_filtersJson ?? ''}'),
                keyArg: (
                  pluginId: widget.pluginId,
                  kind: SourceListKind.popular,
                  query: null,
                  filtersJson: _filtersJson,
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Shown when a source declares no filters (or the schema fails to load).
class _FilterEmpty extends StatelessWidget {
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
            Icon(
              Icons.tune_outlined,
              size: 64,
              color: scheme.onSurfaceVariant.withValues(alpha: 0.5),
            ),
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

/// Result of the filter sheet — either applied [values] or a [reset].
class _FilterResult {
  const _FilterResult({required this.values, this.reset = false});
  final Map<String, dynamic> values;
  final bool reset;
}

/// Modal body that edits a COPY of the filter values and returns them on
/// Apply. One control per [FilterSchema] type.
class _FilterSheetBody extends StatefulWidget {
  const _FilterSheetBody({required this.schema, required this.initial});

  final List<FilterSchema> schema;
  final Map<String, dynamic> initial;

  @override
  State<_FilterSheetBody> createState() => _FilterSheetBodyState();
}

class _FilterSheetBodyState extends State<_FilterSheetBody> {
  late Map<String, dynamic> _v;

  @override
  void initState() {
    super.initState();
    // Copy; clone list values so chip edits don't mutate the parent's map.
    _v = {
      for (final e in widget.initial.entries)
        e.key: e.value is List ? List<String>.from(e.value as List) : e.value,
    };
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: AppSpacing.lg,
          right: AppSpacing.lg,
          top: AppSpacing.sm,
          bottom: MediaQuery.viewInsetsOf(context).bottom + AppSpacing.lg,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: widget.schema.length,
                separatorBuilder: (_, _) =>
                    const SizedBox(height: AppSpacing.md),
                itemBuilder: (_, i) => _control(widget.schema[i]),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => Navigator.of(
                    context,
                  ).pop(const _FilterResult(values: {}, reset: true)),
                  child: Text(t.libraryFilterReset),
                ),
                const SizedBox(width: AppSpacing.sm),
                FilledButton(
                  onPressed: () =>
                      Navigator.of(context).pop(_FilterResult(values: _v)),
                  child: Text(t.sourceDetailFilterApply),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _control(FilterSchema f) {
    final textStyle = Theme.of(context).textTheme.labelLarge;
    switch (f.type) {
      case FilterType.boolean:
        return SwitchListTile.adaptive(
          contentPadding: EdgeInsets.zero,
          title: Text(f.label),
          value: _v[f.key] == true,
          onChanged: (on) => setState(() => _v[f.key] = on),
        );
      case FilterType.select:
        final opts = f.options ?? const <FilterOption>[];
        final value = opts.any((o) => o.value == _v[f.key])
            ? _v[f.key] as String
            : (opts.isNotEmpty ? opts.first.value : null);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(f.label, style: textStyle),
            DropdownButton<String>(
              isExpanded: true,
              value: value,
              items: [
                for (final o in opts)
                  DropdownMenuItem(value: o.value, child: Text(o.label)),
              ],
              onChanged: (val) => setState(() => _v[f.key] = val),
            ),
          ],
        );
      case FilterType.multiselect:
        final opts = f.options ?? const <FilterOption>[];
        final sel = (_v[f.key] as List?)?.cast<String>() ?? const <String>[];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(f.label, style: textStyle),
            const SizedBox(height: AppSpacing.xs),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final o in opts)
                  FilterChip(
                    label: Text(o.label),
                    selected: sel.contains(o.value),
                    onSelected: (on) => setState(() {
                      final next = List<String>.from(sel);
                      if (on) {
                        next.add(o.value);
                      } else {
                        next.remove(o.value);
                      }
                      _v[f.key] = next;
                    }),
                  ),
              ],
            ),
          ],
        );
      case FilterType.text:
        return TextFormField(
          initialValue: (_v[f.key] as String?) ?? '',
          decoration: InputDecoration(
            labelText: f.label,
            border: const OutlineInputBorder(),
          ),
          onChanged: (val) => _v[f.key] = val,
        );
    }
  }
}

/// Canonical (sorted-key) JSON of the filter values, so identical filter
/// selections produce the same `SourceListKey` (value equality) and the
/// notifier dedups / caches correctly.
String _encodeFilters(Map<String, dynamic> values) {
  final keys = values.keys.toList()..sort();
  return jsonEncode({for (final k in keys) k: values[k]});
}
