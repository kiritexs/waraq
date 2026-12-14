// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Global search — searches every enabled source at once, laid out the way
// Mihon's GlobalSearchScreen is: a progress bar under the search field, a
// row of filter chips ("Has results", and a language picker in place of
// Mihon's pinned/all — this app has no pinned sources), then one section
// per source whose header opens that source searched for the same query.
// Each source resolves independently: fast sources show results while
// slow ones keep spinning. Reached from Browse's search icon and by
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
// Only a section with results is tall. Loading, empty and failed sections
// are one line each (as in Mihon), so twenty sources that found nothing do
// not push the one that did off the screen.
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
import '../../../core/utils/logger.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../widgets/adaptive/adaptive.dart';
import '../../../widgets/auto_direction_input.dart';
import '../../../widgets/language_label.dart';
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
/// (Mihon uses five threads; the JS runtime pool here is the tighter
/// limit.)
const int kSearchConcurrency = 4;

/// Card width in a results row at 1x text (grows with larger text).
const double _kResultCardWidth = 124;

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

  /// Language picked in the chips; null searches every language.
  String? _language;

  /// Sources being searched for the current query (snapshot taken when the
  /// query commits — NSFW- and language-filtered).
  List<PluginEntity> _sources = const [];

  /// Per-source state for the current query, keyed by plugin id. Holds
  /// every source asked so far — including ones the language chip now
  /// hides — so switching the chip back costs no second search.
  final Map<String, _SourceSearchState> _states = {};

  /// Bumped on each committed search so late results from a previous one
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

  /// Searches [raw] in the sources the chips select. With [reuse], results
  /// already in for the same query are kept (Mihon does the same when only
  /// the source filter changed) and only the sources without one are asked.
  Future<void> _runSearch(String raw, {bool reuse = false}) async {
    final query = raw.trim();
    final token = ++_token;
    final keep = reuse && query == _query;
    setState(() {
      _query = query;
      _sources = const [];
      if (keep) {
        // An unanswered one is asked again by this search if still shown.
        _states.removeWhere((_, s) => s.loading);
      } else {
        _states.clear();
      }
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
    final language = _language;
    final visible = [
      for (final s in sources)
        if ((showNsfw || !s.isNsfw) &&
            (language == null || s.language == language))
          s,
    ];
    setState(() {
      _sources = visible;
      _resolvingSources = false;
      for (final s in visible) {
        _states.putIfAbsent(s.id, () => const _SourceSearchState.loading());
      }
    });
    final pending = [
      for (final s in visible)
        if (_states[s.id]!.loading) s,
    ];
    if (pending.isEmpty) return;

    final service = await ref.read(pluginServiceProvider.future);
    if (!mounted || token != _token) return;

    // Fan out, but only [kSearchConcurrency] at a time. Firing every
    // source at once meant a user with thirty extensions issued thirty
    // simultaneous requests AND spun up thirty QuickJS runtimes to parse
    // the replies — on a phone, from one keystroke. Each still updates
    // the moment it resolves, so fast sources render immediately and the
    // screen fills progressively either way.
    unawaited(_fanOut(pending, query, token, service));
  }

  /// Runs the per-source searches with a bounded number in flight.
  Future<void> _fanOut(
    List<PluginEntity> pending,
    String query,
    int token,
    PluginService service,
  ) async {
    final queue = List<PluginEntity>.from(pending);
    Future<void> worker() async {
      while (queue.isNotEmpty) {
        // A newer search supersedes this one — stop rather than finish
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
      for (var i = 0; i < kSearchConcurrency && i < pending.length; i++)
        worker(),
    ]);
  }

  void _clear() {
    _controller.clear();
    _focus.requestFocus();
    _runSearch('');
  }

  void _pickLanguage(String? language) {
    if (language == _language) return;
    setState(() => _language = language);
    if (_query.isNotEmpty) _runSearch(_query, reuse: true);
  }

  void _toggleOnlyWithResults(bool value) {
    unawaited(
      ref
          .read(appSettingsServiceProvider)
          .setGlobalSearchOnlyWithResults(value)
          .catchError((Object e) => log.w('[search] filter not saved: $e')),
    );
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

  /// The source's own page, already searching for this query.
  void _openSource(PluginEntity source) {
    context.push(
      Uri(
        path: '/browse/source/${source.id}',
        queryParameters: {'q': _query},
      ).toString(),
    );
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

  /// How many of the shown sources have answered.
  int get _answered =>
      _sources.where((s) => !(_states[s.id]?.loading ?? true)).length;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final onlyWithResults =
        ref.watch(globalSearchOnlyWithResultsProvider).valueOrNull ?? false;
    final showNsfw = ref.watch(showNsfwSourcesProvider).valueOrNull ?? false;
    // The languages on offer come from the installed sources, so the
    // chips are there before the first search, not after it.
    final languages = <String>{
      for (final s
          in ref.watch(globalSearchSourcesProvider).valueOrNull ??
              const <PluginEntity>[])
        if (showNsfw || !s.isNsfw) s.language,
    }.toList()..sort((a, b) => languageLabel(a).compareTo(languageLabel(b)));
    final searching =
        _query.isNotEmpty && (_resolvingSources || _answered < _sources.length);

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
        bottom: _FilterBar(
          onlyWithResults: onlyWithResults,
          onOnlyWithResults: _toggleOnlyWithResults,
          languages: languages.length > 1 ? languages : const [],
          language: _language,
          onLanguage: _pickLanguage,
          // Determinate once the sources are known: "8 of 22 answered".
          progress: !searching
              ? null
              : _sources.isEmpty
              ? 0
              : _answered / _sources.length,
        ),
      ),
      body: _buildBody(t, onlyWithResults: onlyWithResults),
    );
  }

  Widget _buildBody(AppLocalizations t, {required bool onlyWithResults}) {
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
    final ordered = [
      for (final s in _sortedSources)
        if (!onlyWithResults || (_states[s.id]?.hasResults ?? false)) s,
    ];
    if (ordered.isEmpty) {
      // Only reachable with "Has results" on: nothing yet, or nothing at
      // all once every source has answered.
      return _answered < _sources.length
          ? const Center(child: AdaptiveProgressIndicator())
          : _CenteredHint(
              icon: Icons.search_off,
              text: t.globalSearchNothingFound(_query),
            );
    }
    return ListView.builder(
      padding: const EdgeInsets.only(bottom: AppSpacing.lg),
      itemCount: ordered.length,
      itemBuilder: (ctx, i) {
        final source = ordered[i];
        return _SourceSection(
          key: ValueKey(source.id),
          source: source,
          state: _states[source.id] ?? const _SourceSearchState.loading(),
          onOpen: (item) => _open(source, item),
          onOpenSource: () => _openSource(source),
        );
      },
    );
  }
}

/// The chips under the search field, and the progress bar beneath them.
class _FilterBar extends StatelessWidget implements PreferredSizeWidget {
  const _FilterBar({
    required this.onlyWithResults,
    required this.onOnlyWithResults,
    required this.languages,
    required this.language,
    required this.onLanguage,
    required this.progress,
  });

  final bool onlyWithResults;
  final ValueChanged<bool> onOnlyWithResults;

  /// Empty when every source shares one language — nothing to choose.
  final List<String> languages;
  final String? language;
  final ValueChanged<String?> onLanguage;

  /// 0..1 while a search runs; null when idle.
  final double? progress;

  static const double _chipRowHeight = 52;
  static const double _barHeight = 4;

  @override
  Size get preferredSize => const Size.fromHeight(_chipRowHeight + _barHeight);

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: _chipRowHeight,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.sm,
            ),
            children: [
              FilterChip(
                avatar: const Icon(Icons.filter_list, size: 18),
                label: Text(t.globalSearchHasResults),
                selected: onlyWithResults,
                showCheckmark: false,
                onSelected: onOnlyWithResults,
              ),
              if (languages.isNotEmpty) ...[
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: AppSpacing.sm),
                  child: VerticalDivider(width: 1),
                ),
                _LanguageChip(
                  label: t.globalSearchAllLanguages,
                  selected: language == null,
                  onSelected: () => onLanguage(null),
                ),
                for (final l in languages)
                  _LanguageChip(
                    label: languageLabel(l),
                    selected: language == l,
                    onSelected: () => onLanguage(l),
                  ),
              ],
            ],
          ),
        ),
        SizedBox(
          height: _barHeight,
          child: progress == null
              ? const Divider(height: 1)
              : LinearProgressIndicator(value: progress, minHeight: _barHeight),
        ),
      ],
    );
  }
}

class _LanguageChip extends StatelessWidget {
  const _LanguageChip({
    required this.label,
    required this.selected,
    required this.onSelected,
  });

  final String label;
  final bool selected;
  final VoidCallback onSelected;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: AppSpacing.sm),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        onSelected: (_) => onSelected(),
      ),
    );
  }
}

/// One source: a header that opens the source searched for the same
/// query, then its results — a strip of covers, or a single line while
/// loading, when empty and on error. Pure render from the [state] the
/// parent holds — scrolling it off-screen never re-runs the search.
class _SourceSection extends ConsumerWidget {
  const _SourceSection({
    super.key,
    required this.source,
    required this.state,
    required this.onOpen,
    required this.onOpenSource,
  });

  final PluginEntity source;
  final _SourceSearchState state;
  final void Function(NovelCardItem) onOpen;
  final VoidCallback onOpenSource;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    // URLs from this source already saved in the library → the result card
    // shows the in-library bookmark glyph, same as Source Detail.
    final libraryUrls =
        ref.watch(inLibraryNovelUrlsProvider(source.id)).valueOrNull ??
        const <String>{};
    final hideInLibrary =
        ref.watch(hideInLibraryResultsProvider).valueOrNull ?? false;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // container: its own node. Without it the label merged into the
        // section's node, so a screen reader (and a tap on the label's
        // centre) landed on the results instead of the header.
        Semantics(
          container: true,
          button: true,
          label: t.globalSearchOpenSource(source.name),
          excludeSemantics: true,
          child: InkWell(
            onTap: onOpenSource,
            child: Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(
                AppSpacing.lg,
                AppSpacing.sm,
                AppSpacing.sm,
                AppSpacing.sm,
              ),
              child: Row(
                children: [
                  PluginIcon(
                    url: source.iconPath,
                    pluginId: source.id,
                    size: 28,
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          source.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: text.titleSmall,
                        ),
                        Text(
                          languageLabel(source.language),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: text.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  // arrow_forward mirrors itself in right-to-left text.
                  Padding(
                    padding: const EdgeInsets.all(AppSpacing.sm),
                    child: Icon(
                      Icons.arrow_forward,
                      size: 20,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        _body(context, t, libraryUrls, hideInLibrary),
        const SizedBox(height: AppSpacing.sm),
      ],
    );
  }

  Widget _body(
    BuildContext context,
    AppLocalizations t,
    Set<String> libraryUrls,
    bool hideInLibrary,
  ) {
    if (state.loading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: AppSpacing.md),
        child: Center(
          child: SizedBox.square(
            dimension: 16,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
      );
    }
    if (state.error != null) {
      return _RowMessage(
        connectionErrorMessage(context, state.error) ??
            t.globalSearchSourceError,
        icon: Icons.error_outline,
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
    // A 3:4 cover plus the card's two-line title slot, both at the user's
    // text size: a fixed 208 squeezed the covers at 2x.
    final cardWidth = novelCardWidth(context, base: _kResultCardWidth);
    final rowHeight =
        cardWidth / kNovelCoverAspect + novelCardTitleExtent(context);
    return SizedBox(
      height: rowHeight,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
        itemCount: items.length,
        separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.md),
        itemBuilder: (ctx, i) {
          final item = items[i];
          return SizedBox(
            width: cardWidth,
            child: NovelCard(
              title: item.title,
              coverUrl: item.coverUrl,
              inLibrary: libraryUrls.contains(item.url),
              onTap: () => onOpen(item),
            ),
          );
        },
      ),
    );
  }
}

/// A one-line section body: "No results", an error, "all in library".
class _RowMessage extends StatelessWidget {
  const _RowMessage(this.text, {this.icon});

  final String text;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final style = Theme.of(
      context,
    ).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant);
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.xs,
      ),
      child: Row(
        children: [
          if (icon != null) ...[
            Icon(icon, size: 16, color: scheme.error),
            const SizedBox(width: AppSpacing.sm),
          ],
          Expanded(child: Text(text, style: style)),
        ],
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
