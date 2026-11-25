// Global search — searches every enabled source at once. Each source is
// its own section that resolves independently (fast sources show results
// while slow ones keep spinning). Reached from Browse's search icon and by
// tapping a novel's title on Novel Details.
//
// The searches run ONCE per committed query and their results are held in
// this screen's State — NOT in per-row autoDispose providers. That matters
// for two reasons the provider approach got wrong:
//   1. Scrolling a section off-screen used to dispose its provider and
//      re-run the search on scroll-back. State-held results never re-run.
//   2. Sources that returned results float to the TOP (above still-loading
//      and empty sources), which needs the parent to know every source's
//      outcome — impossible when each row owns its own lazy provider.
//
// Results reuse `NovelCard`; tapping one pre-saves the novel via
// `NovelLookupService.findOrCreate` (same as Source Detail) then opens the
// full-screen Novel Details route.

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/database/database.dart';
import '../../../core/plugins/plugin_providers.dart';
import '../../../core/plugins/plugin_service.dart';
import '../../../core/settings/app_settings_service.dart';
import '../../../core/theme/spacing.dart';
import '../../../core/utils/error_messages.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../widgets/adaptive/adaptive.dart';
import '../../../widgets/auto_direction_input.dart';
import '../../../widgets/novel_card.dart';
import '../../../widgets/plugin_icon.dart';
import '../../browse/data/source_list_notifier.dart' show NovelCardItem;
import '../../library/data/library_providers.dart';
import '../../novel_details/data/novel_lookup_service.dart';
import '../data/global_search_providers.dart';

/// Per-source search outcome. `loading` == both fields null.
class _SourceSearchState {
  const _SourceSearchState.loading() : results = null, error = null;
  const _SourceSearchState.data(this.results) : error = null;
  const _SourceSearchState.failed(this.error) : results = null;

  final List<NovelCardItem>? results;
  final Object? error;

  bool get loading => results == null && error == null;
  bool get hasResults => results != null && results!.isNotEmpty;
}

List<NovelCardItem> _mapResults(List<Map<String, dynamic>> raw) => raw
    .map(
      (m) => (
        url: (m['url'] as String?) ?? '',
        title: (m['title'] as String?) ?? '',
        coverUrl: m['coverUrl'] as String?,
      ),
    )
    .where((r) => r.url.isNotEmpty)
    .toList(growable: false);

/// Sources searched at once.
///
/// Higher than the download limit on purpose: the user is WAITING here,
/// and a search that trickles in one source at a time reads as broken.
/// Low enough that the runtime pool is not blown out by a single query.
const int kSearchConcurrency = 4;

class GlobalSearchScreen extends ConsumerStatefulWidget {
  const GlobalSearchScreen({super.key, this.initialQuery});

  /// When non-null/non-empty the search runs immediately (used by the
  /// Novel-Details title tap). Empty → the field auto-focuses instead.
  final String? initialQuery;

  @override
  ConsumerState<GlobalSearchScreen> createState() => _GlobalSearchScreenState();
}

class _GlobalSearchScreenState extends ConsumerState<GlobalSearchScreen> {
  late final TextEditingController _controller;
  final _focus = FocusNode();

  String _query = '';

  /// Sources being searched for the current query (snapshot taken when the
  /// query commits — NSFW-filtered).
  List<PluginEntity> _sources = const [];

  /// Per-source state, keyed by plugin id.
  final Map<String, _SourceSearchState> _states = {};

  /// Bumped on each committed query so late results from a previous query
  /// are discarded.
  int _token = 0;

  /// True while resolving the enabled-source list (before per-source
  /// searches begin).
  bool _resolvingSources = false;

  @override
  void initState() {
    super.initState();
    final initial = (widget.initialQuery ?? '').trim();
    _controller = TextEditingController(text: initial);
    _query = initial;
    if (initial.isEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _focus.requestFocus();
      });
    } else {
      // Providers can't be read in initState synchronously via setState;
      // kick the search after the first frame.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _runSearch(initial);
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _runSearch(String raw) async {
    final query = raw.trim();
    final token = ++_token;
    setState(() {
      _query = query;
      _sources = const [];
      _states.clear();
      _resolvingSources = query.isNotEmpty;
    });
    if (query.isEmpty) return;

    // Resolve the enabled-source list (Drift stream — first emission).
    final showNsfw = ref.read(showNsfwSourcesProvider).valueOrNull ?? false;
    List<PluginEntity> sources;
    try {
      sources = await ref.read(globalSearchSourcesProvider.future);
    } catch (_) {
      sources = const [];
    }
    if (!mounted || token != _token) return;
    final visible = (showNsfw ? sources : sources.where((s) => !s.isNsfw))
        .toList(growable: false);
    setState(() {
      _sources = visible;
      _resolvingSources = false;
      for (final s in visible) {
        _states[s.id] = const _SourceSearchState.loading();
      }
    });
    if (visible.isEmpty) return;

    final service = await ref.read(pluginServiceProvider.future);
    if (!mounted || token != _token) return;

    // Fan out, but only [kSearchConcurrency] at a time. Firing every
    // source at once meant a user with thirty extensions issued thirty
    // simultaneous requests AND spun up thirty QuickJS runtimes to parse
    // the replies — on a phone, from one keystroke. Each still updates
    // the moment it resolves, so fast sources render immediately and the
    // screen fills progressively either way.
    unawaited(_fanOut(visible, query, token, service));
  }

  /// Runs the per-source searches with a bounded number in flight.
  Future<void> _fanOut(
    List<PluginEntity> visible,
    String query,
    int token,
    PluginService service,
  ) async {
    final queue = List<PluginEntity>.from(visible);
    Future<void> worker() async {
      while (queue.isNotEmpty) {
        // A newer query supersedes this one — stop rather than finish
        // work whose results are already discarded.
        if (!mounted || token != _token) return;
        final s = queue.removeAt(0);
        try {
          final rawResults = await service.search(s.id, query, 1);
          if (!mounted || token != _token) return;
          setState(() {
            _states[s.id] = _SourceSearchState.data(_mapResults(rawResults));
          });
        } catch (e) {
          if (!mounted || token != _token) return;
          setState(() => _states[s.id] = _SourceSearchState.failed(e));
        }
      }
    }

    await Future.wait([
      for (var i = 0; i < kSearchConcurrency && i < visible.length; i++)
        worker(),
    ]);
  }

  void _clear() {
    _controller.clear();
    _focus.requestFocus();
    _runSearch('');
  }

  Future<void> _open(PluginEntity source, NovelCardItem item) async {
    final id = await ref
        .read(novelLookupServiceProvider)
        .findOrCreate(
          sourceId: source.id,
          url: item.url,
          title: item.title,
          coverUrl: item.coverUrl,
        );
    if (!mounted) return;
    context.push('/novel/$id');
  }

  /// Sources ordered results-first: has-results → still-loading → empty /
  /// error. Stable within each rank (keeps the source list's own order).
  List<PluginEntity> get _sortedSources {
    int rank(PluginEntity s) {
      final st = _states[s.id];
      if (st == null || st.loading) return 1;
      if (st.hasResults) return 0;
      return 2; // resolved empty or errored
    }

    final indexed = [
      for (var i = 0; i < _sources.length; i++) (source: _sources[i], i: i),
    ];
    indexed.sort((a, b) {
      final byRank = rank(a.source).compareTo(rank(b.source));
      return byRank != 0 ? byRank : a.i.compareTo(b.i);
    });
    return [for (final e in indexed) e.source];
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        title: AutoDirectionInput(
          controller: _controller,
          builder: (context, dir) => TextField(
            controller: _controller,
            focusNode: _focus,
            textDirection: dir,
            textInputAction: TextInputAction.search,
            onSubmitted: _runSearch,
            decoration: InputDecoration(
              hintText: t.globalSearchHint,
              border: InputBorder.none,
            ),
          ),
        ),
        actions: [
          // Rebuild on every keystroke (the AppBar itself only rebuilds when
          // the query commits), so the clear button appears as the user types.
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: _controller,
            builder: (context, value, _) => value.text.isEmpty
                ? const SizedBox.shrink()
                : IconButton(
                    icon: const Icon(Icons.close),
                    tooltip: t.commonClear,
                    onPressed: _clear,
                  ),
          ),
        ],
      ),
      body: _buildBody(t),
    );
  }

  Widget _buildBody(AppLocalizations t) {
    if (_query.isEmpty) {
      return _CenteredHint(
        icon: Icons.travel_explore,
        text: t.globalSearchPrompt,
      );
    }
    if (_resolvingSources) {
      return const Center(child: AdaptiveProgressIndicator());
    }
    if (_sources.isEmpty) {
      return _CenteredHint(
        icon: Icons.extension_off_outlined,
        text: t.globalSearchNoSources,
      );
    }
    final ordered = _sortedSources;
    return ListView.builder(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      itemCount: ordered.length,
      itemBuilder: (ctx, i) {
        final source = ordered[i];
        return _SourceSection(
          key: ValueKey(source.id),
          source: source,
          state: _states[source.id] ?? const _SourceSearchState.loading(),
          onOpen: (item) => _open(source, item),
        );
      },
    );
  }
}

/// One source's results row: header (icon + name + count) above a
/// horizontal strip of result cards. Pure render from the [state] the
/// parent holds — scrolling it off-screen never re-runs the search.
class _SourceSection extends ConsumerWidget {
  const _SourceSection({
    super.key,
    required this.source,
    required this.state,
    required this.onOpen,
  });

  final PluginEntity source;
  final _SourceSearchState state;
  final void Function(NovelCardItem) onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    // URLs from this source already saved in the library → the result card
    // shows the in-library bookmark glyph, same as Source Detail.
    final libraryUrls =
        ref.watch(inLibraryNovelUrlsProvider(source.id)).valueOrNull ??
        const <String>{};
    final hideInLibrary =
        ref.watch(hideInLibraryResultsProvider).valueOrNull ?? false;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.sm,
              AppSpacing.lg,
              AppSpacing.sm,
            ),
            child: Row(
              children: [
                PluginIcon(url: source.iconPath, pluginId: source.id, size: 24),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Text(
                    source.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ),
                if (state.results != null)
                  Text(
                    '${state.results!.length}',
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
          ),
          SizedBox(
            height: 208,
            child: _body(context, t, libraryUrls, hideInLibrary),
          ),
        ],
      ),
    );
  }

  Widget _body(
    BuildContext context,
    AppLocalizations t,
    Set<String> libraryUrls,
    bool hideInLibrary,
  ) {
    if (state.loading) {
      return const Center(child: AdaptiveProgressIndicator());
    }
    if (state.error != null) {
      return _RowMessage(
        connectionErrorMessage(context, state.error) ??
            t.globalSearchSourceError,
      );
    }
    final all = state.results ?? const [];
    final items = hideInLibrary
        ? [
            for (final i in all)
              if (!libraryUrls.contains(i.url)) i,
          ]
        : all;
    // Distinguish "this source found nothing" from "everything it found
    // is already yours" — the second is a success, and reporting it as
    // an empty result would read as the source being broken.
    if (all.isEmpty) return _RowMessage(t.globalSearchSourceEmpty);
    if (items.isEmpty) return _RowMessage(t.globalSearchAllInLibrary);
    return ListView.separated(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      itemCount: items.length,
      separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.md),
      itemBuilder: (ctx, i) {
        final item = items[i];
        return SizedBox(
          width: 124,
          child: NovelCard(
            title: item.title,
            coverUrl: item.coverUrl,
            inLibrary: libraryUrls.contains(item.url),
            onTap: () => onOpen(item),
          ),
        );
      },
    );
  }
}

class _RowMessage extends StatelessWidget {
  const _RowMessage(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: Text(
          text,
          style: Theme.of(
            context,
          ).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
        ),
      ),
    );
  }
}

class _CenteredHint extends StatelessWidget {
  const _CenteredHint({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 48,
              color: scheme.onSurfaceVariant.withValues(alpha: 0.5),
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              text,
              textAlign: TextAlign.center,
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}
