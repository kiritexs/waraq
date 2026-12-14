// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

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

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/database.dart';
import '../../../core/network/guarded_fetch.dart';
import '../../../core/network/url_guard.dart';
import '../../../core/plugins/plugin_icon_storage_service.dart';
import '../../../core/plugins/plugin_installer.dart';
import '../../../core/plugins/plugin_providers.dart';
import '../../../core/settings/app_settings_service.dart';
import '../../../core/theme/spacing.dart';
import '../../../core/utils/error_messages.dart';
import '../../../core/utils/version_compare.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../widgets/adaptive/adaptive.dart';
import '../../../widgets/app_panel.dart';
import '../../../widgets/app_icon.dart';
import '../../../widgets/app_toast.dart';
import '../../../widgets/language_grouped_list.dart';
import '../../../widgets/plugin_icon.dart';
import 'extension_language_filter.dart';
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
        // Each language's header carries "Available" ("Available ·
        // English"), as on the installed list; with no groups yet the
        // section keeps its plain header over the message.
        if (!(availableAsync.valueOrNull?.isNotEmpty ?? false))
          AppSectionHeader(t.availablePluginsSection),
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
                  t.availablePluginsLoadFailed,
            ),
          ),
          data: (plugins) {
            final pending = ref.watch(pendingPluginUpdatesProvider);
            final pendingIds = {for (final p in pending) p.entry.id};
            // The language filter has to reach THIS list above all: the
            // catalogue is where the hundreds of entries are. Filtering
            // only the installed list left the filter looking broken,
            // because the part it visibly failed to shorten was the long
            // part.
            final languages =
                ref.watch(extensionLanguageFilterProvider).valueOrNull ??
                const <String>{};
            final visible = applyLanguageFilter(
              plugins
                  .where((p) => showNsfw || !p.entry.nsfw)
                  // Anything with a pending update is rendered by
                  // `PluginUpdatesSection` above; listing it twice would
                  // give the same plugin two Update buttons.
                  .where((p) => !pendingIds.contains(p.entry.id))
                  .toList(),
              languages,
              (p) => p.entry.language,
            );
            if (visible.isEmpty) {
              return Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: AppSpacing.sm,
                ),
                child: Text(
                  // A filter that hides everything must say so, or the
                  // screen reads as "this repo offers nothing".
                  languages.isEmpty
                      ? t.availablePluginsEmpty
                      : t.availablePluginsEmptyForFilter,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              );
            }
            // Grouped by language, like the installed list above it and
            // like Mihon's catalogue. Ungrouped, this was several
            // hundred rows in whatever order the repos answered in.
            return Column(
              children: languageGroupedChildren(
                items: visible,
                languageOf: (p) => p.entry.language,
                nameOf: (p) => p.entry.name,
                headerPrefix: t.availablePluginsSection,
                rowBuilder: (p) => _AvailablePluginRow(plugin: p),
              ),
            );
          },
        ),
      ],
    );
  }
}

/// Every installed plugin that a repo advertises a newer version of.
///
/// Derived rather than fetched: both inputs are already live streams,
/// so the section empties itself the moment the last update is applied
/// — no invalidation, no stale badge.
/// The message for a failed install.
///
/// Every failure used to land on one string that read "checksum
/// mismatch or network error", so a 404, a blocked address, a bad
/// manifest and a genuine mismatch all announced themselves as a
/// checksum problem. That is worse than a vague message: it names a
/// specific cause, confidently, and is usually wrong — which sends the
/// user (and whoever they report it to) after the wrong thing.
String _installErrorMessage(BuildContext context, Object error) {
  final t = AppLocalizations.of(context);
  // Connection and settings causes first — they are the user's
  // situation, not the repo's fault.
  final connection = connectionErrorMessage(context, error);
  if (connection != null) return connection;
  if (error is PluginChecksumException) {
    return t.availablePluginsInstallChecksum;
  }
  // These two were lumped onto one string, which repeated the mistake
  // being fixed: they fail for different reasons and each carries its
  // own, so show it rather than paraphrasing both into a guess.
  if (error is BlockedRedirectException) {
    return t.availablePluginsInstallBlocked(error.reason);
  }
  if (error is PluginRepoInvalidException) {
    final cause = error.cause;
    return t.availablePluginsInstallBlocked(
      cause is FormatException
          ? (cause.message)
          : cause is StateError
          ? cause.message
          : cause.toString(),
    );
  }
  return t.availablePluginsInstallFailed;
}

final pendingPluginUpdatesProvider = Provider<List<AvailablePlugin>>((ref) {
  final available =
      ref.watch(availablePluginsProvider).valueOrNull ??
      const <AvailablePlugin>[];
  final installed =
      ref.watch(_installedPluginsStreamProvider).valueOrNull ??
      const <PluginEntity>[];
  final versionById = {for (final p in installed) p.id: p.version};

  return [
    for (final a in available)
      if (resolveAvailableRowState(
            installedVersion: versionById[a.entry.id],
            manifestVersion: a.entry.version,
          ) ==
          AvailableRowState.updateAvailable)
        a,
  ];
});

/// "Update available" — the one section on Extensions that is a to-do
/// list rather than a catalogue.
///
/// It renders nothing at all when empty. A permanently visible
/// "0 updates" header trains the user to stop reading the top of the
/// screen, which is exactly where the actionable item appears.
class PluginUpdatesSection extends ConsumerStatefulWidget {
  const PluginUpdatesSection({super.key});

  @override
  ConsumerState<PluginUpdatesSection> createState() =>
      _PluginUpdatesSectionState();
}

class _PluginUpdatesSectionState extends ConsumerState<PluginUpdatesSection> {
  bool _updatingAll = false;

  Future<void> _updateAll(List<AvailablePlugin> pending) async {
    if (_updatingAll) return;
    setState(() => _updatingAll = true);
    final t = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.maybeOf(context);
    var done = 0;
    try {
      // Sequential on purpose: each install writes the plugins table and
      // fetches JS. Firing a dozen at once on a phone hotspot is how you
      // turn "update all" into "half of them failed".
      for (final plugin in pending) {
        try {
          await installAvailablePlugin(ref, plugin);
          done++;
        } catch (_) {
          // Keep going — one dead repo shouldn't strand the rest.
        }
      }
      if (!mounted) return;
      if (done == pending.length) {
        messenger?.showInfoToast(t.extensionUpdatesDone(done));
      } else {
        messenger?.showErrorToast(
          t.extensionUpdatesPartial(done, pending.length),
        );
      }
    } finally {
      if (mounted) setState(() => _updatingAll = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final showNsfw = ref.watch(showNsfwSourcesProvider).valueOrNull ?? false;
    final pending = ref
        .watch(pendingPluginUpdatesProvider)
        .where((p) => showNsfw || !p.entry.nsfw)
        .toList(growable: false);

    if (pending.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppSectionHeader(
          '${t.extensionUpdatesSection} · ${pending.length}',
          trailing: pending.length > 1
              ? TextButton(
                  onPressed: _updatingAll ? null : () => _updateAll(pending),
                  child: _updatingAll
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: AdaptiveProgressIndicator(),
                        )
                      : Text(t.extensionUpdatesUpdateAll),
                )
              : null,
        ),
        AppPanel(
          children: [
            for (final plugin in pending) _AvailablePluginRow(plugin: plugin),
          ],
        ),
        const SizedBox(height: AppSpacing.xl),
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

/// Installs (or updates) one available plugin and persists its icon.
///
/// Lifted out of the row's State so "Update all" runs the identical
/// path a single Update button does — two implementations of install
/// would drift, and the icon-refresh step is exactly the kind of thing
/// a second copy forgets.
Future<void> installAvailablePlugin(
  WidgetRef ref,
  AvailablePlugin plugin,
) async {
  final service = await ref.read(pluginRepoServiceProvider.future);
  await service.installFromAvailable(plugin);
  // Eagerly persist the icon to the permanent app-docs store the moment
  // the plugin is installed — the analog of saving a cover at
  // add-to-library. `overwrite: true` refreshes it on an update whose
  // icon URL changed. Best-effort in its OWN try so a failed icon save
  // never reports the (successful) install as failed.
  //
  // This IS the offline tier, not a strengthening of one. An earlier
  // version of this comment claimed CachedNetworkImage "already
  // guarantees offline rendering after one view"; testing against a repo
  // that was then taken offline showed it does not. When this save is
  // skipped the icons render from the network for as long as the server
  // answers and vanish the moment it stops — which is also why the
  // failure was invisible for so long.
  try {
    final iconUrl = plugin.resolvedIconUrl;
    if (iconUrl != null && iconUrl.isNotEmpty) {
      final store = await ref.read(pluginIconStorageProvider.future);
      await store.saveIcon(
        id: plugin.entry.id,
        iconUrl: iconUrl,
        overwrite: true,
        // Same host the user typed when adding the repo — the icon sits
        // beside the plugin.js that already gets this exemption.
        trustedHosts: trustedHostsFor(plugin.repoUrl),
      );
    }
  } catch (_) {
    // Icon persistence is best-effort — offline rendering is covered by
    // the CachedNetworkImage disk cache regardless.
  }
}

class _AvailablePluginRowState extends ConsumerState<_AvailablePluginRow> {
  bool _installing = false;

  Future<void> _install() async {
    if (_installing) return;
    setState(() => _installing = true);
    final messenger = ScaffoldMessenger.maybeOf(context);
    try {
      await installAvailablePlugin(ref, widget.plugin);
    } catch (e) {
      // Surface a connection-aware message — a generic
      // "install failed" toast in the middle of a network outage
      // sends the user hunting for a plugin bug that isn't there.
      if (!mounted) return;
      messenger?.showErrorToast(_installErrorMessage(context, e));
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
      // In the app's language when the repository named itself in it.
      ..write(
        ' · ${widget.plugin.repoNameIn(Localizations.localeOf(context).languageCode)}',
      );

    // At large text a labelled button took half the row and the version
    // change ("v1.2.0 → v1.3.0") was cut to "v1.2.0 →…". There the button
    // keeps its meaning as an icon with a tooltip / screen-reader label.
    final compact = MediaQuery.textScalerOf(context).scale(14) / 14 >= 1.3;
    // The app theme greys every IconButton's glyph; on a filled one that
    // is grey on indigo, so these restate the filled colours.
    final filled = IconButton.styleFrom(
      backgroundColor: scheme.primary,
      foregroundColor: scheme.onPrimary,
    );
    const spinner = SizedBox(
      width: 18,
      height: 18,
      child: AdaptiveProgressIndicator(),
    );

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
      trailing: compact
          ? switch (state) {
              AvailableRowState.upToDate => IconButton(
                onPressed: null,
                tooltip: t.availablePluginsAlreadyInstalled,
                icon: const Icon(Icons.check),
              ),
              AvailableRowState.updateAvailable => IconButton.filled(
                style: filled,
                onPressed: _installing ? null : _install,
                tooltip: t.availablePluginsUpdate,
                icon: _installing ? spinner : Icon(AppIcons.extensionUpdate),
              ),
              AvailableRowState.notInstalled => IconButton.filled(
                style: filled,
                onPressed: _installing ? null : _install,
                tooltip: t.availablePluginsInstall,
                icon: _installing
                    ? spinner
                    : const Icon(Icons.download_outlined),
              ),
            }
          : switch (state) {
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
