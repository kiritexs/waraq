// Browse tab — Mihon/Tachiyomi-style three sub-tabs:
//
//   Sources    — browse-only view of installed enabled plugins
//                (tap → Source Detail). No lifecycle actions here.
//                Disabled plugins hidden.
//   Extensions — lifecycle view: installed plugins (with manage menu —
//                Settings/Disable/Uninstall) + Phase 5 will add the
//                Available section. Both grouped by language.
//   Migrate    — move library novels from one source to another
//                (placeholder — full design in ARCHITECTURE.md §21)
//
// Tab order pairs Sources & Extensions ("what I have" vs "what I can
// install"); Migrate sits on the right. See ARCHITECTURE.md §16.9.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/database/database.dart';
import '../../../core/plugins/plugin_providers.dart';
import '../../../core/plugins/plugin_settings_service.dart';
import '../../../core/settings/app_settings_service.dart';
import '../../../core/theme/spacing.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../widgets/adaptive/adaptive.dart';
import '../../../widgets/app_icon.dart';
import '../../../widgets/app_snack_bar.dart';
import '../../plugin_repos/ui/available_plugins_section.dart';
import '../../plugin_repos/ui/plugin_repos_section.dart';
import '../../plugin_repos/ui/plugin_settings_sheet.dart';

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
          bottom: TabBar(
            tabs: [
              Tab(text: t.browseTabSources),
              Tab(text: t.browseTabExtensions),
              Tab(text: t.browseTabMigrate),
            ],
          ),
        ),
        body: const TabBarView(
          children: [_SourcesTab(), _ExtensionsTab(), _MigrateTab()],
        ),
      ),
    );
  }
}

// ─── Sources tab — browse-only ──────────────────────────────────────

class _SourcesTab extends ConsumerWidget {
  const _SourcesTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pluginsAsync = ref.watch(installedSourcesProvider);
    // Default to false until the stream resolves — matches the
    // service's own default and keeps NSFW rows hidden during the
    // first-frame race.
    final showNsfw = ref.watch(showNsfwSourcesProvider).valueOrNull ?? false;
    return pluginsAsync.when(
      loading: () => const Center(child: AdaptiveProgressIndicator()),
      error: (e, _) => Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Text('Failed to read plugins:\n$e'),
        ),
      ),
      data: (plugins) {
        final visible = showNsfw
            ? plugins
            : plugins.where((p) => !p.isNsfw).toList(growable: false);
        if (visible.isEmpty) return const _SourcesEmptyState();
        return _LanguageGroupedList(
          plugins: visible,
          rowBuilder: (p) => _SourceRow(plugin: p),
        );
      },
    );
  }
}

class _SourceRow extends StatelessWidget {
  const _SourceRow({required this.plugin});

  final PluginEntity plugin;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ListTile(
      leading: Icon(AppIcons.extension, color: scheme.primary),
      title: Text(plugin.name),
      subtitle: Text('v${plugin.version}${plugin.isNsfw ? " · 18+" : ""}'),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => context.push('/browse/source/${plugin.id}'),
    );
  }
}

class _SourcesEmptyState extends StatelessWidget {
  const _SourcesEmptyState();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(AppIcons.extensionOff, size: 64, color: scheme.outline),
            const SizedBox(height: AppSpacing.lg),
            Text(
              'No sources installed',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Install a plugin to discover and read novels.',
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.lg),
            FilledButton.icon(
              icon: const Icon(Icons.cloud_download_outlined),
              label: const Text('Browse Extensions'),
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
  bool _searchExpanded = false;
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

  void _expandSearch() {
    setState(() => _searchExpanded = true);
    // Focus the field on the next frame so the keyboard pops up.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focusNode.requestFocus();
    });
  }

  void _collapseSearch() {
    _focusNode.unfocus();
    _controller.clear();
    setState(() {
      _searchExpanded = false;
      _query = '';
    });
  }

  /// Commits the query — only fires on Enter (`onSubmitted`), never on
  /// every keystroke. The user explicitly asked for "click Enter to
  /// search" semantics so the list doesn't re-render mid-typing.
  void _onSubmitted(String value) {
    setState(() => _query = value.trim());
  }

  /// Case-insensitive substring match on plugin.name.
  List<PluginEntity> _filter(List<PluginEntity> plugins) {
    if (_query.isEmpty) return plugins;
    final needle = _query.toLowerCase();
    return plugins.where((p) => p.name.toLowerCase().contains(needle)).toList();
  }

  @override
  Widget build(BuildContext context) {
    final pluginsAsync = ref.watch(allInstalledPluginsProvider);
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      children: [
        const PluginReposSection(),
        const SizedBox(height: AppSpacing.xl),
        const _DevInstallCard(),
        const SizedBox(height: AppSpacing.xl),
        const AvailablePluginsSection(),
        const SizedBox(height: AppSpacing.xl),
        _InstalledHeader(
          searchExpanded: _searchExpanded,
          controller: _controller,
          focusNode: _focusNode,
          onExpand: _expandSearch,
          onCollapse: _collapseSearch,
          onSubmitted: _onSubmitted,
        ),
        const SizedBox(height: AppSpacing.sm),
        pluginsAsync.when(
          loading: () => const Padding(
            padding: EdgeInsets.all(AppSpacing.lg),
            child: Center(child: AdaptiveProgressIndicator()),
          ),
          error: (e, _) => Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Text('Failed to read plugins: $e'),
          ),
          data: (plugins) {
            if (plugins.isEmpty) {
              return Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Text(
                  'No extensions installed yet.',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              );
            }
            final filtered = _filter(plugins);
            if (filtered.isEmpty) {
              return Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Text(
                  'No extensions match "$_query".',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              );
            }
            return _LanguageGroupedList(
              plugins: filtered,
              shrinkWrap: true,
              rowBuilder: (p) => _ExtensionRow(plugin: p),
            );
          },
        ),
      ],
    );
  }
}

/// Section header for the Installed list with an expandable search.
/// Collapsed: "Installed" label + search icon button.
/// Expanded: a `TextField` filling the row + close button. Filter only
/// commits on Enter (`onSubmitted`), so the list doesn't re-render on
/// every keystroke.
class _InstalledHeader extends StatelessWidget {
  const _InstalledHeader({
    required this.searchExpanded,
    required this.controller,
    required this.focusNode,
    required this.onExpand,
    required this.onCollapse,
    required this.onSubmitted,
  });

  final bool searchExpanded;
  final TextEditingController controller;
  final FocusNode focusNode;
  final VoidCallback onExpand;
  final VoidCallback onCollapse;
  final ValueChanged<String> onSubmitted;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    if (!searchExpanded) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
        child: Row(
          children: [
            Expanded(
              child: Text(
                'Installed',
                style: Theme.of(
                  context,
                ).textTheme.titleSmall?.copyWith(color: scheme.outline),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.search),
              tooltip: 'Search extensions',
              onPressed: onExpand,
            ),
          ],
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: controller,
              focusNode: focusNode,
              textInputAction: TextInputAction.search,
              decoration: const InputDecoration(
                hintText: 'Search installed extensions',
                prefixIcon: Icon(Icons.search),
                isDense: true,
              ),
              onSubmitted: onSubmitted,
            ),
          ),
          IconButton(
            icon: const Icon(Icons.close),
            tooltip: 'Close search',
            onPressed: onCollapse,
          ),
        ],
      ),
    );
  }
}

class _DevInstallCard extends ConsumerWidget {
  const _DevInstallCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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
            const SizedBox(height: AppSpacing.sm),
            // Real-world Arabic plugin hitting kolnovel.com. Lets us
            // shake out the host API + reader against live data
            // without setting up a plugin repo.
            OutlinedButton.icon(
              icon: const Icon(Icons.cloud_download_outlined),
              label: const Text('Install KolNovel (live)'),
              onPressed: () => _installKolnovelPlugin(context, ref),
            ),
            const SizedBox(height: AppSpacing.sm),
            // Sibling instance pointed at the free.kolnovel.com mirror.
            OutlinedButton.icon(
              icon: const Icon(Icons.cloud_download_outlined),
              label: const Text('Install Free KolNovel (live)'),
              onPressed: () => _installFreeKolnovelPlugin(context, ref),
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
      messenger.showSnackBar(
        const SnackBar(content: Text('Test source installed')),
      );
      controller.animateTo(_kSourcesIndex);
    } catch (e) {
      messenger.showErrorSnackBar(
        SnackBar(content: Text('Install failed: $e')),
      );
    }
  }

  Future<void> _installKolnovelPlugin(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final installer = ref.read(pluginInstallerProvider);
    final messenger = ScaffoldMessenger.of(context);
    final controller = DefaultTabController.of(context);
    try {
      final pluginJs = await rootBundle.loadString(
        'test/fixtures/kolnovel_plugin/plugin.js',
      );
      await installer.install(
        id: 'kolnovel',
        name: 'KolNovel (dev)',
        language: 'ar',
        version: '1.0.0',
        repoUrl: 'https://kolnovel.com/repo',
        jsCode: pluginJs,
      );
      messenger.showSnackBar(
        const SnackBar(content: Text('KolNovel installed')),
      );
      controller.animateTo(_kSourcesIndex);
    } catch (e) {
      messenger.showErrorSnackBar(
        SnackBar(content: Text('Install failed: $e')),
      );
    }
  }

  Future<void> _installFreeKolnovelPlugin(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final installer = ref.read(pluginInstallerProvider);
    final messenger = ScaffoldMessenger.of(context);
    final controller = DefaultTabController.of(context);
    try {
      final pluginJs = await rootBundle.loadString(
        'test/fixtures/freekolnovel_plugin/plugin.js',
      );
      await installer.install(
        id: 'freekolnovel',
        name: 'Free KolNovel (dev)',
        language: 'ar',
        version: '1.0.0',
        repoUrl: 'https://free.kolnovel.com/repo',
        jsCode: pluginJs,
      );
      messenger.showSnackBar(
        const SnackBar(content: Text('Free KolNovel installed')),
      );
      controller.animateTo(_kSourcesIndex);
    } catch (e) {
      messenger.showErrorSnackBar(
        SnackBar(content: Text('Install failed: $e')),
      );
    }
  }
}

class _ExtensionRow extends ConsumerWidget {
  const _ExtensionRow({required this.plugin});

  final PluginEntity plugin;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    return ListTile(
      leading: Icon(
        AppIcons.extension,
        color: plugin.enabled
            ? scheme.primary
            : Theme.of(context).disabledColor,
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
    // `settings: [...]` array (ARCHITECTURE.md §22.5). Cached per
    // pluginId by `pluginSettingsSchemaProvider`.
    final schemaAsync = ref.watch(pluginSettingsSchemaProvider(plugin.id));
    final hasSchema = schemaAsync.valueOrNull?.isNotEmpty ?? false;
    return PopupMenuButton<_ExtensionAction>(
      icon: const Icon(Icons.more_vert),
      tooltip: 'Manage extension',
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
              Text(plugin.enabled ? 'Disable' : 'Enable'),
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
              Text('Uninstall', style: TextStyle(color: scheme.error)),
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
    final installer = ref.read(pluginInstallerProvider);
    final messenger = ScaffoldMessenger.of(context);
    switch (action) {
      case _ExtensionAction.settings:
        await showPluginSettingsSheet(context, plugin: plugin);
      case _ExtensionAction.toggleEnabled:
        await installer.setEnabled(plugin.id, enabled: !plugin.enabled);
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              plugin.enabled
                  ? '${plugin.name} disabled'
                  : '${plugin.name} enabled',
            ),
          ),
        );
      case _ExtensionAction.uninstall:
        if (!context.mounted) return;
        final confirmed = await showAdaptiveDestructiveDialog(
          context: context,
          title: 'Uninstall ${plugin.name}?',
          message:
              'Novels added via this source stay in your library but become '
              'read-only. You can reinstall the plugin later to resume reading.',
          destructiveLabel: 'Uninstall',
        );
        if (confirmed == true) {
          await installer.uninstall(plugin.id);
          messenger.showSnackBar(
            SnackBar(content: Text('${plugin.name} uninstalled')),
          );
        }
    }
  }
}

// ─── Migrate tab (placeholder; spec in ARCHITECTURE.md §21) ─────────

class _MigrateTab extends StatelessWidget {
  const _MigrateTab();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.swap_horiz_outlined, size: 64, color: scheme.outline),
            const SizedBox(height: AppSpacing.lg),
            Text(
              'Migrate library between sources',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Move your saved novels from one source to another, transferring '
              'reading progress and bookmarks. Useful when a source goes down '
              'or a better translation appears elsewhere.\n\n'
              'Coming after the core read flow lands. See ARCHITECTURE.md §21.',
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

// ─── Helpers ────────────────────────────────────────────────────────

/// Renders [plugins] (which must already be sorted by language → name)
/// into a flat list, inserting a section header whenever the language
/// changes between consecutive rows.
class _LanguageGroupedList extends StatelessWidget {
  const _LanguageGroupedList({
    required this.plugins,
    required this.rowBuilder,
    this.shrinkWrap = false,
  });

  final List<PluginEntity> plugins;
  final Widget Function(PluginEntity) rowBuilder;
  final bool shrinkWrap;

  @override
  Widget build(BuildContext context) {
    final children = <Widget>[];
    String? lastLang;
    for (final p in plugins) {
      if (p.language != lastLang) {
        if (lastLang != null) children.add(const Divider(height: 1));
        children.add(_LanguageHeader(language: p.language));
        lastLang = p.language;
      }
      children.add(rowBuilder(p));
    }
    return ListView(
      shrinkWrap: shrinkWrap,
      physics: shrinkWrap ? const NeverScrollableScrollPhysics() : null,
      padding: EdgeInsets.zero,
      children: children,
    );
  }
}

class _LanguageHeader extends StatelessWidget {
  const _LanguageHeader({required this.language});

  final String language;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      color: scheme.surfaceContainerHighest,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.sm,
      ),
      child: Text(
        _languageLabel(language),
        style: Theme.of(context).textTheme.labelMedium?.copyWith(
          color: scheme.onSurfaceVariant,
          letterSpacing: 0.5,
        ),
      ),
    );
  }

  /// BCP-47 tag → user-facing label. Add cases as new languages are
  /// supported. Falls back to the upper-cased tag itself.
  String _languageLabel(String tag) {
    return switch (tag.toLowerCase()) {
      'en' => 'English',
      'ar' => 'العربية',
      'fa' => 'فارسی',
      'he' => 'עברית',
      'ur' => 'اردو',
      'es' => 'Español',
      'fr' => 'Français',
      'de' => 'Deutsch',
      'it' => 'Italiano',
      'pt' => 'Português',
      'ru' => 'Русский',
      'zh' => '中文',
      'ja' => '日本語',
      'ko' => '한국어',
      'tr' => 'Türkçe',
      'id' => 'Bahasa Indonesia',
      'vi' => 'Tiếng Việt',
      'th' => 'ไทย',
      _ => tag.toUpperCase(),
    };
  }
}
