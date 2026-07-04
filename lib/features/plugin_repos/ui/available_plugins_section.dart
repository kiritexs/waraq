// Available plugins section — Phase 5a + 5c.
//
// Lists plugins advertised by every enabled `plugin_repos` row. Tap
// Install on a row → downloads `plugin.js`, sha256-verifies against
// the manifest's `checksum`, persists into `plugins` via the existing
// `PluginInstaller.install`.
//
// Row state matrix (see `_AvailableRowState`):
//   - notInstalled → primary "Install" button.
//   - updateAvailable (manifest version > installed) → primary
//     "Update" button with the "v1.0 → v1.1" delta in the subtitle.
//     installFromAvailable replaces on conflict via
//     PluginInstaller.install, so the same code path handles install
//     and update without a separate API.
//   - upToDate → disabled outlined "Installed" button.
//
// Versions are compared via `compareVersions` (lib/core/utils/version_compare.dart).

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/database.dart';
import '../../../core/plugins/plugin_providers.dart';
import '../../../core/settings/app_settings_service.dart';
import '../../../core/theme/spacing.dart';
import '../../../core/utils/error_messages.dart';
import '../../../core/utils/version_compare.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../widgets/adaptive/adaptive.dart';
import '../../../widgets/app_icon.dart';
import '../../../widgets/app_snack_bar.dart';
import '../../../widgets/plugin_icon.dart';
import '../data/plugin_repo_providers.dart';
import '../data/plugin_repo_service.dart';

/// One of three states each Available row can be in. Public so the
/// unit test that pins the install/update/installed decision can
/// reference the enum directly.
enum AvailableRowState { notInstalled, updateAvailable, upToDate }

/// Maps installed + manifest versions to the row's action state.
/// Public for the unit test in
/// `test/features/plugin_repos/available_plugins_state_test.dart`.
AvailableRowState resolveAvailableRowState({
  required String? installedVersion,
  required String manifestVersion,
}) {
  if (installedVersion == null) return AvailableRowState.notInstalled;
  if (isNewerVersion(manifestVersion, installedVersion)) {
    return AvailableRowState.updateAvailable;
  }
  return AvailableRowState.upToDate;
}

class AvailablePluginsSection extends ConsumerWidget {
  const AvailablePluginsSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final availableAsync = ref.watch(availablePluginsProvider);
    // Hidden-by-default — same fallback rule as Sources.
    final showNsfw = ref.watch(showNsfwSourcesProvider).valueOrNull ?? false;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
          child: Text(
            t.availablePluginsSection,
            style: Theme.of(
              context,
            ).textTheme.titleSmall?.copyWith(color: scheme.outline),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        availableAsync.when(
          loading: () => const Padding(
            padding: EdgeInsets.all(AppSpacing.lg),
            child: Center(child: AdaptiveProgressIndicator()),
          ),
          error: (e, _) => Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Text(
              // Show the localized "no internet" line when the repo
              // sync failed for connection reasons — far more useful
              // than a raw stack-trace-ish string.
              connectionErrorMessage(context, e) ??
                  'Failed to load available plugins: $e',
            ),
          ),
          data: (plugins) {
            final visible = showNsfw
                ? plugins
                : plugins.where((p) => !p.entry.nsfw).toList(growable: false);
            if (visible.isEmpty) {
              return Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: AppSpacing.sm,
                ),
                child: Text(
                  t.availablePluginsEmpty,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              );
            }
            return Column(
              children: [
                for (final plugin in visible)
                  _AvailablePluginRow(plugin: plugin),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _AvailablePluginRow extends ConsumerStatefulWidget {
  const _AvailablePluginRow({required this.plugin});

  final AvailablePlugin plugin;

  @override
  ConsumerState<_AvailablePluginRow> createState() =>
      _AvailablePluginRowState();
}

class _AvailablePluginRowState extends ConsumerState<_AvailablePluginRow> {
  bool _installing = false;

  Future<void> _install() async {
    if (_installing) return;
    setState(() => _installing = true);
    final t = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.maybeOf(context);
    try {
      final service = await ref.read(pluginRepoServiceProvider.future);
      await service.installFromAvailable(widget.plugin);
    } catch (e) {
      // Surface a connection-aware message — a generic
      // "install failed" snackbar in the middle of a network outage
      // sends the user hunting for a plugin bug that isn't there.
      if (!mounted) return;
      messenger?.showErrorSnackBar(
        SnackBar(
          content: Text(
            connectionErrorMessage(context, e) ??
                t.availablePluginsInstallFailed,
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _installing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final installed = ref.watch(
      _installedPluginByIdProvider(widget.plugin.entry.id),
    );

    final state = resolveAvailableRowState(
      installedVersion: installed?.version,
      manifestVersion: widget.plugin.entry.version,
    );

    final subtitle = StringBuffer('v${widget.plugin.entry.version}');
    if (state == AvailableRowState.updateAvailable) {
      // Show the delta inline so the user sees what version they're
      // jumping to before tapping Update.
      subtitle
        ..clear()
        ..write('v${installed!.version} → v${widget.plugin.entry.version}');
    }
    subtitle
      ..write(' · ${widget.plugin.entry.language}')
      ..write(widget.plugin.entry.nsfw ? ' · 18+' : '')
      ..write(' · ${widget.plugin.repoName}');

    return ListTile(
      leading: PluginIcon(url: widget.plugin.resolvedIconUrl),
      title: Text(widget.plugin.entry.name),
      subtitle: Text(
        subtitle.toString(),
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
          color: state == AvailableRowState.updateAvailable
              ? scheme.primary
              : scheme.onSurfaceVariant,
        ),
      ),
      trailing: switch (state) {
        AvailableRowState.upToDate => OutlinedButton(
          onPressed: null,
          child: Text(t.availablePluginsAlreadyInstalled),
        ),
        AvailableRowState.updateAvailable => FilledButton.icon(
          onPressed: _installing ? null : _install,
          icon: _installing
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: AdaptiveProgressIndicator(),
                )
              : Icon(AppIcons.extensionUpdate),
          label: Text(t.availablePluginsUpdate),
        ),
        AvailableRowState.notInstalled => FilledButton(
          onPressed: _installing ? null : _install,
          child: _installing
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: AdaptiveProgressIndicator(),
                )
              : Text(t.availablePluginsInstall),
        ),
      },
    );
  }
}

/// Drift stream of every installed plugin. Re-emits on install /
/// uninstall / enable-disable so the "Installed" disabled state on
/// Available rows stays live without manual invalidation.
final _installedPluginsStreamProvider = StreamProvider<List<PluginEntity>>((
  ref,
) {
  final installer = ref.watch(pluginInstallerProvider);
  return installer.watchAll();
});

/// Returns the installed `PluginEntity` matching [pluginId], or null
/// if the user hasn't installed that plugin yet.
final _installedPluginByIdProvider = Provider.family<PluginEntity?, String>((
  ref,
  id,
) {
  final installedAsync = ref.watch(_installedPluginsStreamProvider);
  final installed = installedAsync.valueOrNull ?? const <PluginEntity>[];
  for (final p in installed) {
    if (p.id == id) return p;
  }
  return null;
});
