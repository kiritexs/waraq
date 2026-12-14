// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Browse tab — Mihon/Tachiyomi-style three sub-tabs:
//
//   Sources    — browse-only view of installed enabled plugins
//                (tap → Source Detail). No lifecycle actions here.
//                Disabled plugins hidden.
//   Extensions — lifecycle view: installed plugins (with manage menu —
//                Settings/Disable/Uninstall) + Phase 5 will add the
//                Available section. Both grouped by language.
//   Migrate    — move library novels from one source to another
//                (placeholder)
//
// Tab order pairs Sources & Extensions ("what I have" vs "what I can
// install"); Migrate sits on the right.

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/database/database.dart';
import '../../../core/plugins/plugin_icon_storage_service.dart';
import '../../../core/plugins/plugin_providers.dart';
import '../../../core/settings/app_settings_service.dart';
import '../../../core/plugins/plugin_base_url.dart';
import '../../../core/theme/spacing.dart';
import '../../../core/utils/logger.dart';
import '../../../core/utils/search_normalize.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../widgets/app_panel.dart';
import '../../../widgets/content_width.dart';
import '../../../widgets/language_grouped_list.dart';
import '../../plugin_repos/ui/extension_language_filter.dart';
import '../../../widgets/adaptive/adaptive.dart';
import '../../../widgets/app_icon.dart';
import '../../../widgets/app_toast.dart';
import '../../../widgets/error_state.dart';
import '../../../widgets/plugin_icon.dart';
import '../../../widgets/segmented_tabs.dart';
import '../../../widgets/source_health_badge.dart';
import '../../local_source/data/local_novels_provider.dart';
import '../../migrate/ui/migrate_sources_tab.dart';
import '../../plugin_repos/data/plugin_repo_providers.dart';
import '../../plugin_repos/ui/available_plugins_section.dart';
import '../../plugin_repos/ui/plugin_settings_sheet.dart';
import '../../../widgets/app_sheet/app_sheets.dart';

// Tab index constants — keep in sync with [TabBar] order below.
const int _kSourcesIndex = 0;
const int _kExtensionsIndex = 1;
// Migrate is index 2 — referenced by future routes only.

/// Stream of installed enabled plugins, sorted by (language, name).
/// Used by Sources tab — disabled plugins are hidden here.
final installedSourcesProvider = StreamProvider<List<PluginEntity>>((ref) {
  final installer = ref.watch(pluginInstallerProvider);
  return installer.watchAll(enabledOnly: true);
});

/// `pluginId -> site host`, derived once per plugin-list change.
///
/// The host is read with a regex over the plugin's whole JS source, so
/// it must NOT happen per row build — a source list rebuilds whenever
/// any watched stream ticks, and re-scanning every installed plugin's
/// source on each of those frames is real work for a subtitle.
final sourceHostsProvider = Provider<Map<String, String>>((ref) {
  final plugins =
      ref.watch(installedSourcesProvider).valueOrNull ?? const <PluginEntity>[];
  final out = <String, String>{};
  for (final p in plugins) {
    final host = hostFromJs(p.jsCode);
    if (host != null) out[p.id] = host;
  }
  return out;
});

/// Stream of ALL installed plugins (enabled + disabled), sorted by
/// (language, name). Used by Extensions tab — needs the full list so
/// users can re-enable plugins they previously disabled.
final allInstalledPluginsProvider = StreamProvider<List<PluginEntity>>((ref) {
  final installer = ref.watch(pluginInstallerProvider);
  return installer.watchAll();
});

class BrowseScreen extends ConsumerWidget {
  const BrowseScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: Text(t.tabBrowse),
          actions: [
            // Repositories belong to the Extensions tab only. Showing
            // the icon on Sources and Migrate would make it read as a
            // screen-level action and offer a destination that has
            // nothing to do with what is on screen.
            Builder(
              builder: (ctx) =>
                  _RepoAction(controller: DefaultTabController.of(ctx)),
            ),
            IconButton(
              icon: const Icon(Icons.search),
              tooltip: t.sourceDetailSearch,
              onPressed: () => context.push('/search'),
            ),
          ],
        ),
        body: Column(
          children: [
            // Segmented control rather than the AppBar's underline
            // TabBar — see `segmented_tabs.dart` for why. It sits in the
            // BODY so it inherits the page background instead of the
            // AppBar's, which is what makes it read as a control rather
            // than as chrome.
            ContentWidth(
              child: Builder(
                builder: (ctx) => SegmentedTabs(
                  controller: DefaultTabController.of(ctx),
                  labels: [
                    t.browseTabSources,
                    t.browseTabExtensions,
                    t.browseTabMigrate,
                  ],
                ),
              ),
            ),
            const Expanded(
              child: TabBarView(
                children: [
                  _SourcesTab(),
                  _ExtensionsTab(),
                  MigrateSourcesTab(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Sources tab — browse-only ──────────────────────────────────────

/// App-bar shortcut to extension repositories, shown only while the
/// Extensions tab is selected.
///
/// Watches the controller's ANIMATION rather than its index so it
/// appears mid-swipe, at the same moment the tab it belongs to starts
/// arriving — reacting only on settle makes it pop in a beat late,
/// which reads as a glitch.
class _RepoAction extends StatefulWidget {
  const _RepoAction({required this.controller});

  final TabController controller;

  @override
  State<_RepoAction> createState() => _RepoActionState();
}

class _RepoActionState extends State<_RepoAction> {
  @override
  void initState() {
    super.initState();
    widget.controller.animation?.addListener(_onTick);
  }

  @override
  void didUpdateWidget(_RepoAction old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      old.controller.animation?.removeListener(_onTick);
      widget.controller.animation?.addListener(_onTick);
    }
  }

  @override
  void dispose() {
    widget.controller.animation?.removeListener(_onTick);
    super.dispose();
  }

  void _onTick() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final pos =
        widget.controller.animation?.value ??
        widget.controller.index.toDouble();
    // Fade with distance from the Extensions tab, so a half-completed
    // swipe shows a half-faded icon instead of a hard cut.
    final visible = (1 - (pos - _kExtensionsIndex).abs()).clamp(0.0, 1.0);
    if (visible == 0) return const SizedBox.shrink();

    return Opacity(
      opacity: visible,
      child: IconButton(
        icon: const Icon(Icons.inventory_2_outlined),
        tooltip: t.browseManageRepos,
        // Ignore taps while it is mostly transparent — a control the
        // user can barely see should not be one they can hit.
        onPressed: visible < 0.5
            ? null
            : () => context.push('/more/settings/extension-repos'),
      ),
    );
  }
}

class _SourcesTab extends ConsumerWidget {
  const _SourcesTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final pluginsAsync = ref.watch(installedSourcesProvider);
    // Default to false until the stream resolves — matches the
    // service's own default and keeps NSFW rows hidden during the
    // first-frame race.
    final showNsfw = ref.watch(showNsfwSourcesProvider).valueOrNull ?? false;
    return pluginsAsync.when(
      loading: () => const Center(child: AdaptiveProgressIndicator()),
      error: (e, _) => ErrorState(
        message: t.browseLoadSourcesFailed,
        details: e.toString(),
        retryLabel: t.commonRetry,
        onRetry: () => ref.invalidate(installedSourcesProvider),
      ),
      data: (plugins) {
        final visible = showNsfw
            ? plugins
            : plugins.where((p) => !p.isNsfw).toList(growable: false);
        // "My files" sits ABOVE the installed sources and is shown even
        // when there are none — a user with no extensions can still read
        // their own chapters, and that is exactly the person who most
        // needs to be told so.
        return ContentGutter(
          builder: (context, gutter) => ListView(
            padding: EdgeInsets.only(
              left: gutter,
              right: gutter,
              bottom: MediaQuery.paddingOf(context).bottom,
            ),
            children: [
              const _MyFilesSection(),
              if (visible.isEmpty)
                const _SourcesEmptyState(compact: true)
              else
                LanguageGroupedList(
                  items: visible,
                  languageOf: (p) => p.language,
                  nameOf: (p) => p.name,
                  rowBuilder: (p) => _SourceRow(plugin: p),
                  shrinkWrap: true,
                  // This list has no side padding of its own.
                  panelPadding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.lg,
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// The local source's entry point, at the top of Sources.
///
/// Deliberately a section of its own rather than a row inside the
/// language groups: it is not a language, it never needs installing,
/// and it is the one source that always works.
class _MyFilesSection extends ConsumerWidget {
  const _MyFilesSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final size = ref.watch(localLibrarySizeProvider).valueOrNull;
    final hasContent = size != null && size.novels > 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LanguageHeader.label(t.browseOnThisDevice),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          child: AppPanel(
            children: [
              ListTile(
                leading: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: scheme.primaryContainer,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    Icons.folder_outlined,
                    size: 20,
                    color: scheme.onPrimaryContainer,
                  ),
                ),
                title: Text(t.browseMyFiles),
                // Count when there is one, the pitch when there isn't — an
                // empty row saying "0 novels" tells a new user nothing about
                // what this is for.
                subtitle: Text(
                  hasContent
                      ? t.browseMyFilesCount(size.novels, size.chapters)
                      : t.browseMyFilesEmpty,
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/browse/local'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SourceRow extends ConsumerWidget {
  const _SourceRow({required this.plugin});

  final PluginEntity plugin;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final failing =
        ref.watch(failingSourcesProvider).valueOrNull ??
        const <String, DateTime>{};
    final notResponding = failing.containsKey(plugin.id);

    return ListTile(
      leading: PluginIcon(url: plugin.iconPath, pluginId: plugin.id),
      title: Text(plugin.name),
      // The site, not the version. This tab answers "where do I read
      // from"; a version number is install bookkeeping and belongs on
      // Extensions. The host is also what the user recognises when a
      // source starts failing.
      // A Wrap, not a Row: when the site and the badge do not both fit,
      // the badge moves to its own line instead of cutting the site name
      // (at 2x the badge stayed whole and the host read "novel…").
      subtitle: Wrap(
        spacing: AppSpacing.sm,
        runSpacing: AppSpacing.xs,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            [
              ref.watch(sourceHostsProvider)[plugin.id] ?? 'v${plugin.version}',
              if (plugin.isNsfw) '18+',
            ].join(' · '),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          if (notResponding) const SourceHealthBadge(),
        ],
      ),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => context.push('/browse/source/${plugin.id}'),
    );
  }
}

class _SourcesEmptyState extends StatelessWidget {
  const _SourcesEmptyState({this.compact = false});

  /// Sits below the "My files" section rather than owning the screen, so
  /// it must not centre itself in infinite height.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    if (compact) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.xxl,
          AppSpacing.lg,
          AppSpacing.lg,
        ),
        child: Column(
          children: [
            Text(
              t.browseSourcesEmptyTitle,
              style: Theme.of(context).textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              t.browseSourcesEmptyBody,
              textAlign: TextAlign.center,
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
            ),
          ],
        ),
      );
    }
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              AppIcons.extensionOff,
              size: 64,
              color: scheme.onSurfaceVariant.withValues(alpha: 0.5),
            ),
            const SizedBox(height: AppSpacing.lg),
            Text(
              t.browseSourcesEmptyTitle,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              t.browseSourcesEmptyBody,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.lg),
            FilledButton.icon(
              icon: const Icon(Icons.cloud_download_outlined),
              label: Text(t.browseSourcesEmptyCta),
              onPressed: () {
                DefaultTabController.of(context).animateTo(_kExtensionsIndex);
              },
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Extensions tab — lifecycle + install ───────────────────────────

class _ExtensionsTab extends ConsumerStatefulWidget {
  const _ExtensionsTab();

  @override
  ConsumerState<_ExtensionsTab> createState() => _ExtensionsTabState();
}

class _ExtensionsTabState extends ConsumerState<_ExtensionsTab> {
  String _query = '';
  late final TextEditingController _controller;
  late final FocusNode _focusNode;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController();
    _focusNode = FocusNode();
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _clearSearch() {
    _focusNode.unfocus();
    _controller.clear();
    setState(() => _query = '');
  }

  /// Commits the query — only fires on Enter (`onSubmitted`), never on
  /// every keystroke. The user explicitly asked for "click Enter to
  /// search" semantics so the list doesn't re-render mid-typing.
  void _onSubmitted(String value) {
    setState(() => _query = value.trim());
  }

  /// Case-insensitive substring match on plugin.name, then the stored
  /// language filter. Both, in that order — searching a name inside a
  /// language you have filtered out should still find nothing, which is
  /// what the user asked for by setting the filter.
  List<PluginEntity> _filter(List<PluginEntity> plugins, Set<String> langs) {
    var out = plugins;
    if (_query.isNotEmpty) {
      final needle = normalizeForSearch(_query);
      out = out
          .where((p) => normalizeForSearch(p.name).contains(needle))
          .toList();
    }
    return applyLanguageFilter(out, langs, (p) => p.language);
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final pluginsAsync = ref.watch(allInstalledPluginsProvider);
    final languageFilter =
        ref.watch(extensionLanguageFilterProvider).valueOrNull ?? const {};
    return RefreshIndicator(
      onRefresh: () => _refresh(ref),
      child: ContentGutter(
        builder: (context, gutter) => ListView(
          // Explicit, though redundant TODAY: a ListView with no
          // controller is the primary scroll view, and Flutter already
          // gives those AlwaysScrollableScrollPhysics — which is why the
          // pull works on a page shorter than the viewport, the state you
          // get with no repos synced. Giving this list a ScrollController
          // later would quietly drop that default and break the pull on
          // exactly that page, so it is pinned here and in
          // `extensions_refresh_test.dart`.
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.fromLTRB(
            gutter + AppSpacing.lg,
            AppSpacing.lg,
            gutter + AppSpacing.lg,
            AppSpacing.lg + MediaQuery.paddingOf(context).bottom,
          ),
          children: [
            // Search first, because it filters what is below it. Buried
            // behind a magnifier icon it was invisible to anyone with more
            // than a handful of extensions installed — which is exactly
            // who needs it.
            Row(
              children: [
                Expanded(
                  child: _ExtensionSearchField(
                    controller: _controller,
                    focusNode: _focusNode,
                    query: _query,
                    onSubmitted: _onSubmitted,
                    onClear: _clearSearch,
                  ),
                ),
                // Offered from the languages actually present across BOTH
                // lists — an option for a language nothing is written in
                // filters to an empty screen.
                ExtensionLanguageFilterButton(
                  available: {
                    for (final p in pluginsAsync.valueOrNull ?? const [])
                      p.language,
                    for (final a
                        in ref.watch(availablePluginsProvider).valueOrNull ??
                            const [])
                      a.entry.language,
                  },
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            // Pending updates lead — the only actionable item on the page.
            const PluginUpdatesSection(),
            // INSTALLED above AVAILABLE. What you already have is what you
            // came to check on, search through and manage; the catalogue is
            // for the rarer trip. The previous order made the list of things
            // you don't have the first thing on the screen.
            // Each language's header carries "Installed" ("Installed ·
            // English") over its own panel — the approved board 5A. With
            // no groups yet (loading, error, empty) the section keeps its
            // plain header, so the message below it is never unlabelled.
            if (!(pluginsAsync.valueOrNull?.isNotEmpty ?? false))
              AppSectionHeader(t.browseInstalledSection),
            pluginsAsync.when(
              loading: () => const Padding(
                padding: EdgeInsets.all(AppSpacing.lg),
                child: Center(child: AdaptiveProgressIndicator()),
              ),
              error: (e, _) => Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: ErrorState(
                  message: t.browseLoadSourcesFailed,
                  details: e.toString(),
                  retryLabel: t.commonRetry,
                  onRetry: () => ref.invalidate(allInstalledPluginsProvider),
                ),
              ),
              data: (plugins) {
                if (plugins.isEmpty) {
                  return Padding(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: Text(
                      t.browseExtensionsEmpty,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  );
                }
                final filtered = _filter(plugins, languageFilter);
                if (filtered.isEmpty) {
                  return Padding(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: Text(
                      t.browseExtensionsNoMatch(_query),
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  );
                }
                return LanguageGroupedList(
                  items: filtered,
                  languageOf: (p) => p.language,
                  nameOf: (p) => p.name,
                  shrinkWrap: true,
                  headerPrefix: t.browseInstalledSection,
                  rowBuilder: (p) => _ExtensionRow(plugin: p),
                );
              },
            ),
            const SizedBox(height: AppSpacing.xl),
            const AvailablePluginsSection(),
            const SizedBox(height: AppSpacing.xl),
            const _DevInstallCard(),
          ],
        ),
      ),
    );
  }

  /// Re-syncs every repo, then rebuilds both lists.
  ///
  /// Syncing FIRST is the point: invalidating the providers alone
  /// re-reads manifests the service may serve from its own cache, so a
  /// pull would appear to do something and change nothing.
  Future<void> _refresh(WidgetRef ref) async {
    try {
      final service = await ref.read(pluginRepoServiceProvider.future);
      final repos = await ref.read(pluginReposStreamProvider.future);
      for (final repo in repos) {
        // One unreachable repo must not abort the others — that is the
        // repo whose sync the user is most likely pulling to retry.
        try {
          await service.syncRepo(repo.id);
        } catch (_) {}
      }
    } catch (_) {
      // Offline, or no repos yet. The invalidate below still refreshes
      // the installed list, which is the half that works offline.
    }
    ref.invalidate(availablePluginsProvider);
    ref.invalidate(allInstalledPluginsProvider);
  }
}

/// Always-visible search box above the installed extension list.
///
/// Commits on Enter (`onSubmitted`) rather than per keystroke — the
/// list regroups by language on every rebuild, and filtering mid-word
/// made it jump under the user's thumb.
class _ExtensionSearchField extends StatelessWidget {
  const _ExtensionSearchField({
    required this.controller,
    required this.focusNode,
    required this.query,
    required this.onSubmitted,
    required this.onClear,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final String query;
  final ValueChanged<String> onSubmitted;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    // Listen to the controller so the Clear button appears as the user
    // types. The parent only rebuilds on submit, so without this the
    // button wouldn't show until the query was already committed.
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, value, _) => TextField(
        controller: controller,
        focusNode: focusNode,
        textInputAction: TextInputAction.search,
        onSubmitted: onSubmitted,
        decoration: InputDecoration(
          isDense: true,
          hintText: t.browseSearchExtensionsHint,
          prefixIcon: const Icon(Icons.search, size: 20),
          // Show Clear whenever there is anything to clear — including
          // a committed query the user has since backspaced out of the
          // field, where the list is still filtered but the box looks
          // empty.
          suffixIcon: (value.text.isEmpty && query.isEmpty)
              ? null
              : IconButton(
                  icon: const Icon(Icons.close, size: 18),
                  tooltip: t.commonCancel,
                  onPressed: onClear,
                ),
        ),
      ),
    );
  }
}

class _DevInstallCard extends ConsumerWidget {
  const _DevInstallCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // DEBUG ONLY. This shipped visible in release builds: a
    // tertiary-coloured "Install test source (dev)" card sitting on
    // Browse > Extensions for every user, whose own copy says it would
    // be removed before v1. Worse, its button is useless there —
    // `TestFixtureInterceptor` short-circuits `example-novels.test` to
    // bundled HTML only in debug, so in release the install reaches for
    // a domain that does not resolve and fails with a network error
    // about a source the user never chose.
    //
    // Gated rather than deleted: it is genuinely useful for exercising
    // the read flow end-to-end without a real source.
    if (!kDebugMode) return const SizedBox.shrink();

    final scheme = Theme.of(context).colorScheme;
    return Card(
      color: scheme.tertiaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.science_outlined, color: scheme.onTertiaryContainer),
                const SizedBox(width: AppSpacing.md),
                Text(
                  'Developer',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: scheme.onTertiaryContainer,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Install a bundled plugin to exercise the read flow '
              'end-to-end. Removed before v1 ships.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: scheme.onTertiaryContainer,
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            // Fake "Test Source" against bundled HTML fixtures — wired
            // through TestFixtureInterceptor in debug mode.
            FilledButton.icon(
              icon: const Icon(Icons.download),
              label: const Text('Install test source (dev)'),
              onPressed: () => _installTestPlugin(context, ref),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _installTestPlugin(BuildContext context, WidgetRef ref) async {
    final installer = ref.read(pluginInstallerProvider);
    final messenger = ScaffoldMessenger.of(context);
    final controller = DefaultTabController.of(context);
    try {
      final pluginJs = await rootBundle.loadString(
        'test/fixtures/test_plugin/plugin.js',
      );
      await installer.install(
        id: 'test_source',
        name: 'Test Source (dev)',
        language: 'en',
        version: '1.0.0',
        repoUrl: 'https://example-novels.test/repo',
        jsCode: pluginJs,
      );
      messenger.showInfoToast('Test source installed');
      controller.animateTo(_kSourcesIndex);
    } catch (e) {
      // Debug-only card: the detail goes to the log, not the screen.
      log.w('[dev] test source install failed: $e');
      messenger.showErrorToast('Install failed — see the log');
    }
  }
}

class _ExtensionRow extends ConsumerWidget {
  const _ExtensionRow({required this.plugin});

  final PluginEntity plugin;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ListTile(
      leading: PluginIcon(
        url: plugin.iconPath,
        pluginId: plugin.id,
        enabled: plugin.enabled,
      ),
      title: Text(plugin.name),
      subtitle: Text(
        'v${plugin.version}'
        '${plugin.isNsfw ? " · 18+" : ""}'
        '${plugin.enabled ? "" : " · disabled"}',
      ),
      trailing: _ExtensionRowMenu(plugin: plugin),
    );
  }
}

enum _ExtensionAction { settings, toggleEnabled, uninstall }

class _ExtensionRowMenu extends ConsumerWidget {
  const _ExtensionRowMenu({required this.plugin});

  final PluginEntity plugin;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final t = AppLocalizations.of(context);
    // Hide the Settings menu item when the plugin declares no
    // `settings: [...]` array.
    //
    // This is a CHEAP SOURCE-TEXT CHECK on purpose. It used to
    // `ref.watch(pluginSettingsSchemaProvider(plugin.id))`, which meant
    // that merely RENDERING this list executed every installed plugin's
    // entire top-level source — so one hostile or merely slow plugin
    // froze the whole Extensions screen, and could never be removed
    // because Uninstall lives in this very menu. Reading a schema now
    // happens only when the settings sheet is actually opened (and even
    // then in a bounded sandbox isolate). Cost of the swap: a plugin
    // that merely mentions "settings" in a comment shows the item and
    // opens a sheet with nothing in it — a far better failure than an
    // unremovable frozen screen.
    final hasSchema = plugin.jsCode.contains('settings');
    return PopupMenuButton<_ExtensionAction>(
      icon: const Icon(Icons.more_vert),
      tooltip: t.browseManageExtension,
      itemBuilder: (_) => [
        if (hasSchema)
          PopupMenuItem(
            value: _ExtensionAction.settings,
            child: Row(
              children: [
                const Icon(Icons.settings_outlined),
                const SizedBox(width: AppSpacing.md),
                Text(t.pluginSettingsMenuItem),
              ],
            ),
          ),
        PopupMenuItem(
          value: _ExtensionAction.toggleEnabled,
          child: Row(
            children: [
              Icon(
                plugin.enabled
                    ? Icons.visibility_off_outlined
                    : Icons.visibility_outlined,
              ),
              const SizedBox(width: AppSpacing.md),
              Text(
                plugin.enabled
                    ? t.browseExtensionDisable
                    : t.browseExtensionEnable,
              ),
            ],
          ),
        ),
        const PopupMenuDivider(),
        PopupMenuItem(
          value: _ExtensionAction.uninstall,
          child: Row(
            children: [
              Icon(Icons.delete_outline, color: scheme.error),
              const SizedBox(width: AppSpacing.md),
              Text(
                t.browseExtensionUninstall,
                style: TextStyle(color: scheme.error),
              ),
            ],
          ),
        ),
      ],
      onSelected: (action) => _handleAction(context, ref, action),
    );
  }

  Future<void> _handleAction(
    BuildContext context,
    WidgetRef ref,
    _ExtensionAction action,
  ) async {
    final t = AppLocalizations.of(context);
    final installer = ref.read(pluginInstallerProvider);
    final messenger = ScaffoldMessenger.of(context);
    switch (action) {
      case _ExtensionAction.settings:
        await showPluginSettingsSheet(context, plugin: plugin);
      case _ExtensionAction.toggleEnabled:
        await installer.setEnabled(plugin.id, enabled: !plugin.enabled);
        messenger.showInfoToast(
          plugin.enabled
              ? t.browseExtensionDisabled(plugin.name)
              : t.browseExtensionEnabled(plugin.name),
        );
      case _ExtensionAction.uninstall:
        if (!context.mounted) return;
        final confirmed = await confirmPermanentAction(
          context: context,
          title: t.browseExtensionUninstallTitle(plugin.name),
          message: t.browseExtensionUninstallBody,
          confirmLabel: t.browseExtensionUninstall,
          icon: Icons.delete_outline,
        );
        if (confirmed == true) {
          await installer.uninstall(plugin.id);
          // Best-effort: drop the locally-saved icon (a reinstall re-caches
          // it). Never blocks / fails the uninstall.
          ref
              .read(pluginIconStorageProvider)
              .valueOrNull
              ?.removeIcon(plugin.id);
          messenger.showInfoToast(t.browseExtensionUninstalled(plugin.name));
        }
    }
  }
}

// ─── Helpers ────────────────────────────────────────────────────────

/// Renders [plugins] (which must already be sorted by language → name)
/// into a flat list, inserting a section header whenever the language
/// changes between consecutive rows.
