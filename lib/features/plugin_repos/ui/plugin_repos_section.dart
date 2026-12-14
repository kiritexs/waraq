// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Extension repositories — the body of the Extension repositories screen.
//
// One panel: a row per repository (name, last sync or "Off") with a menu
// for Sync now / Turn off-on / Edit URL / Remove (Remove acts at once
// with an Undo toast), then a labelled "Add" row.

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/database.dart';
import '../../../core/theme/spacing.dart';
import '../../../core/utils/error_messages.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../widgets/adaptive/adaptive.dart';
import '../data/plugin_repo_providers.dart';
import '../data/plugin_repo_service.dart';
import '../data/repo_names.dart';
import '../../../widgets/error_state.dart';
import '../../../widgets/app_sheet/app_sheets.dart';
import '../../../core/utils/logger.dart';
import '../../../widgets/app_panel.dart';
import '../../../widgets/app_toast.dart';
import '../../../core/utils/relative_time.dart';

/// The repositories list: an explainer, then one panel holding a row per
/// repository and a labelled "Add" row — the same panel-and-row shapes as
/// every other settings page. (It was stock `ListTile`s under a header
/// that repeated the app-bar title.)
class PluginReposSection extends ConsumerWidget {
  const PluginReposSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final reposAsync = ref.watch(pluginReposStreamProvider);
    final addRow = AppListRow(
      leadingIcon: Icons.add_link,
      title: t.pluginReposAddAction,
      onTap: () => showAddRepoSheet(context, ref),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(
            AppSpacing.xs,
            0,
            AppSpacing.xs,
            AppSpacing.md,
          ),
          child: Text(
            t.pluginReposExplainer,
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
          ),
        ),
        reposAsync.when(
          loading: () => const Padding(
            padding: EdgeInsets.all(AppSpacing.lg),
            child: Center(child: AdaptiveProgressIndicator()),
          ),
          error: (e, _) => Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: ErrorState(
              message: t.pluginReposLoadFailed,
              details: e.toString(),
              retryLabel: t.commonRetry,
              onRetry: () => ref.invalidate(pluginReposStreamProvider),
            ),
          ),
          data: (repos) => AppPanel(
            children: [
              if (repos.isEmpty)
                AppListRow(
                  leadingIcon: Icons.cloud_off_outlined,
                  title: t.pluginReposEmpty,
                ),
              for (final r in repos) _PluginRepoRow(repo: r),
              addRow,
            ],
          ),
        ),
      ],
    );
  }
}

class _PluginRepoRow extends ConsumerStatefulWidget {
  const _PluginRepoRow({required this.repo});

  final PluginRepoEntity repo;

  @override
  ConsumerState<_PluginRepoRow> createState() => _PluginRepoRowState();
}

class _PluginRepoRowState extends ConsumerState<_PluginRepoRow> {
  bool _syncing = false;

  Future<void> _syncNow() async {
    if (_syncing) return;
    setState(() => _syncing = true);
    final t = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.maybeOf(context);
    try {
      final service = await ref.read(pluginRepoServiceProvider.future);
      await service.syncRepo(widget.repo.id);
    } catch (e) {
      if (!mounted) return;
      messenger?.showErrorToast(
        connectionErrorMessage(context, e) ?? t.pluginReposSyncFailed,
      );
    } finally {
      if (mounted) setState(() => _syncing = false);
    }
  }

  Future<void> _setEnabled(bool enabled) async {
    final t = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.maybeOf(context);
    try {
      final service = await ref.read(pluginRepoServiceProvider.future);
      await service.setRepoEnabled(widget.repo.id, enabled: enabled);
    } catch (e) {
      log.w('[repos] turn ${enabled ? 'on' : 'off'} failed: $e');
      messenger?.showErrorToast(t.pluginReposToggleFailed);
    }
  }

  Future<void> _remove() async {
    final t = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final repo = widget.repo;
    final service = await ref.read(pluginRepoServiceProvider.future);
    try {
      await service.removeRepo(repo.id);
    } catch (e) {
      log.w('[repos] remove failed: $e');
      messenger.showErrorToast(t.pluginReposRemoveFailed);
      return;
    }
    messenger.showUndoToast(
      t.pluginReposRemoved,
      undoLabel: t.commonUndo,
      onUndo: () => unawaited(
        service.restoreRepo(repo).catchError((Object e) {
          log.w('[repos] undo remove failed: $e');
          messenger.showErrorToast(t.pluginReposRestoreFailed);
        }),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final repo = widget.repo;
    final name = repo.displayNameIn(
      Localizations.localeOf(context).languageCode,
    );
    // Off reads as off in words and in its icon, not by dimming the row
    // (a dimmed row falls under the contrast floor).
    return AppListRow(
      leadingIcon: repo.enabled
          ? Icons.cloud_outlined
          : Icons.cloud_off_outlined,
      title: name ?? repo.url,
      subtitle: repo.enabled
          ? _formatLastSynced(context, repo.lastSyncedAt)
          : t.pluginReposOff,
      trailing: PopupMenuButton<_RepoAction>(
        icon: _syncing
            ? const SizedBox(
                width: 18,
                height: 18,
                child: AdaptiveProgressIndicator(),
              )
            : const Icon(Icons.more_vert),
        enabled: !_syncing,
        onSelected: (action) {
          switch (action) {
            case _RepoAction.sync:
              _syncNow();
            case _RepoAction.toggle:
              _setEnabled(!repo.enabled);
            case _RepoAction.edit:
              showEditRepoSheet(context, ref, repo);
            case _RepoAction.remove:
              _remove();
          }
        },
        itemBuilder: (_) => [
          if (repo.enabled)
            PopupMenuItem(
              value: _RepoAction.sync,
              child: Row(
                children: [
                  const Icon(Icons.refresh),
                  const SizedBox(width: AppSpacing.md),
                  Text(t.pluginReposSyncNow),
                ],
              ),
            ),
          PopupMenuItem(
            value: _RepoAction.toggle,
            child: Row(
              children: [
                Icon(
                  repo.enabled
                      ? Icons.cloud_off_outlined
                      : Icons.cloud_outlined,
                ),
                const SizedBox(width: AppSpacing.md),
                Text(repo.enabled ? t.pluginReposTurnOff : t.pluginReposTurnOn),
              ],
            ),
          ),
          PopupMenuItem(
            value: _RepoAction.edit,
            child: Row(
              children: [
                const Icon(Icons.edit_outlined),
                const SizedBox(width: AppSpacing.md),
                Text(t.pluginReposEdit),
              ],
            ),
          ),
          const PopupMenuDivider(),
          PopupMenuItem(
            value: _RepoAction.remove,
            child: Row(
              children: [
                Icon(Icons.delete_outline, color: scheme.error),
                const SizedBox(width: AppSpacing.md),
                Text(
                  t.pluginReposRemove,
                  style: TextStyle(color: scheme.error),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _formatLastSynced(BuildContext context, DateTime? lastSynced) {
    final t = AppLocalizations.of(context);
    if (lastSynced == null) return t.pluginReposLastSyncedNever;
    final age = DateTime.now().difference(lastSynced);
    if (age.inSeconds < 60) return t.pluginReposLastSyncedJust;
    final when = compactAgo(context, lastSynced, withYear: true);
    return age.inDays < 7 ? t.timeAgo(when) : when;
  }
}

enum _RepoAction { sync, toggle, edit, remove }

// ─── Add-repo sheet ──────────────────────────────────────────────

/// Opens the add-repository sheet.
///
/// Public because first-run setup needs the same sheet: a second
/// implementation would be a second place for URL validation and the
/// duplicate check to drift.
Future<void> showAddRepoSheet(BuildContext context, WidgetRef ref) =>
    _showRepoUrlSheet(context, ref);

/// Opens the same sheet pre-filled, to move an existing repo to a
/// different URL — a repo that moved host, or a typo caught after the
/// fact. Previously the only route was remove-and-re-add, which is a
/// destructive action standing in for an edit.
Future<void> showEditRepoSheet(
  BuildContext context,
  WidgetRef ref,
  PluginRepoEntity repo,
) => _showRepoUrlSheet(context, ref, editing: repo);

/// Asks for the repository URL, then adds (or re-points) it before the
/// sheet closes: the fetch can fail, and the user fixes the URL in place.
Future<void> _showRepoUrlSheet(
  BuildContext context,
  WidgetRef ref, {
  PluginRepoEntity? editing,
}) async {
  final t = AppLocalizations.of(context);
  await showAppTextInputSheet(
    context: context,
    title: editing == null
        ? t.pluginReposAddDialogTitle
        : t.pluginReposEditDialogTitle,
    hint: t.pluginReposAddDialogHint,
    initialValue: editing?.url ?? '',
    confirmLabel: editing == null
        ? t.pluginReposAddAction
        : t.pluginReposSaveAction,
    keyboardType: TextInputType.url,
    prefixIcon: Icons.link,
    onSubmit: (url) async {
      try {
        final service = await ref.read(pluginRepoServiceProvider.future);
        if (editing == null) {
          await service.addRepo(url);
        } else {
          await service.updateRepoUrl(editing.id, url);
        }
        return null;
      } catch (e) {
        log.w('[repos] add/edit failed: $e');
        // The connection-aware message when the manifest could not be
        // fetched — "no internet" is not "bad URL / malformed JSON".
        final duplicate =
            e is PluginRepoInvalidException &&
            e.cause is StateError &&
            (e.cause as StateError).message.contains('already uses this URL');
        final connection = context.mounted
            ? connectionErrorMessage(context, e)
            : null;
        return connection ??
            (duplicate ? t.pluginReposDuplicateUrl : t.pluginReposAddFailed);
      }
    },
  );
}
