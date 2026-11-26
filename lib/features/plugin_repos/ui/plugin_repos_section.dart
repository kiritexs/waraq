// Plugin repositories section — Phase 5a MVP.
//
// Renders inside Browse → Extensions, above the Dev install card.
// Section header with title + Add button on the right; a list of
// `ListTile` rows showing each repo's URL + last-synced timestamp;
// per-row overflow menu with Sync-now and Remove (destructive
// confirm).

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/database/database.dart';
import '../../../core/theme/spacing.dart';
import '../../../core/utils/error_messages.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../widgets/adaptive/adaptive.dart';
import '../../../widgets/app_snack_bar.dart';
import '../data/plugin_repo_providers.dart';
import '../data/plugin_repo_service.dart';
import '../data/repo_names.dart';
import '../../../widgets/error_state.dart';

class PluginReposSection extends ConsumerWidget {
  const PluginReposSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final reposAsync = ref.watch(pluginReposStreamProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  t.pluginReposSectionTitle,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.add_link),
                tooltip: t.pluginReposAddAction,
                onPressed: () => showAddRepoDialog(context, ref),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.sm,
            0,
            AppSpacing.sm,
            AppSpacing.sm,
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
          data: (repos) {
            if (repos.isEmpty) {
              return Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: AppSpacing.sm,
                ),
                child: Text(
                  t.pluginReposEmpty,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              );
            }
            return Column(
              children: [for (final r in repos) _PluginRepoRow(repo: r)],
            );
          },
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
      // Connection-aware copy — a "sync failed" snackbar during a real
      // outage misleads the user into blaming the repo, not the network.
      if (!mounted) return;
      messenger?.showErrorSnackBar(
        SnackBar(
          content: Text(
            connectionErrorMessage(context, e) ?? t.pluginReposSyncFailed,
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _syncing = false);
    }
  }

  Future<void> _confirmRemove() async {
    final t = AppLocalizations.of(context);
    final confirmed = await showAdaptiveDestructiveDialog(
      context: context,
      title: t.pluginReposRemoveConfirmTitle,
      message: t.pluginReposRemoveConfirmBody,
      destructiveLabel: t.pluginReposRemove,
      cancelLabel: t.pluginReposCancel,
    );
    if (confirmed != true) return;
    final service = await ref.read(pluginRepoServiceProvider.future);
    await service.removeRepo(widget.repo.id);
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    // In the app's language when the repository named itself in it.
    final name = widget.repo.displayNameIn(
      Localizations.localeOf(context).languageCode,
    );
    return ListTile(
      leading: Icon(Icons.cloud_outlined, color: scheme.primary),
      title: Text(
        name ?? widget.repo.url,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Text(
        _formatLastSynced(context, widget.repo.lastSyncedAt),
        style: Theme.of(
          context,
        ).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
      ),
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
            case _RepoAction.edit:
              showEditRepoDialog(context, ref, widget.repo);
            case _RepoAction.remove:
              _confirmRemove();
          }
        },
        itemBuilder: (_) => [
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
    final diff = DateTime.now().difference(lastSynced);
    if (diff.inSeconds < 60) return t.pluginReposLastSyncedJust;
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    final locale = Localizations.localeOf(context).toString();
    try {
      return DateFormat.yMMMd(locale).format(lastSynced);
    } catch (_) {
      return DateFormat.yMMMd().format(lastSynced);
    }
  }
}

enum _RepoAction { sync, edit, remove }

// ─── Add-repo dialog ──────────────────────────────────────────────

/// Opens the add-repository dialog.
///
/// Public because first-run setup needs the same dialog: a second
/// implementation would be a second place for URL validation and the
/// duplicate check to drift.
Future<void> showAddRepoDialog(BuildContext context, WidgetRef ref) async {
  await showDialog<void>(
    context: context,
    builder: (_) => _AddRepoDialog(parentRef: ref),
  );
}

/// Opens the same dialog pre-filled, to move an existing repo to a
/// different URL — a repo that moved host, or a typo caught after the
/// fact. Previously the only route was remove-and-re-add, which is a
/// destructive action standing in for an edit.
Future<void> showEditRepoDialog(
  BuildContext context,
  WidgetRef ref,
  PluginRepoEntity repo,
) async {
  await showDialog<void>(
    context: context,
    builder: (_) => _AddRepoDialog(parentRef: ref, editing: repo),
  );
}

class _AddRepoDialog extends StatefulWidget {
  const _AddRepoDialog({required this.parentRef, this.editing});

  final WidgetRef parentRef;

  /// Null for an add; the row being re-pointed for an edit.
  final PluginRepoEntity? editing;

  @override
  State<_AddRepoDialog> createState() => _AddRepoDialogState();
}

class _AddRepoDialogState extends State<_AddRepoDialog> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.editing?.url ?? '',
  );
  bool _adding = false;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _onAdd() async {
    // Re-entry guard: the FilledButton is disabled while `_adding` is
    // true, but the TextField's `onSubmitted: (_) => _onAdd()` bypasses
    // that, so a slow URL + an Enter keypress could fire two concurrent
    // addRepo() calls AND two Navigator.pop()s (the second popping the
    // underlying Browse screen).
    if (_adding) return;
    final url = _controller.text.trim();
    if (url.isEmpty) return;
    setState(() {
      _adding = true;
      _error = null;
    });
    try {
      final service = await widget.parentRef.read(
        pluginRepoServiceProvider.future,
      );
      final editing = widget.editing;
      if (editing == null) {
        await service.addRepo(url);
      } else {
        await service.updateRepoUrl(editing.id, url);
      }
      if (!mounted) return;
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      // Show the connection-aware message in the dialog's inline error
      // slot when the add failed because the manifest couldn't be
      // fetched — distinguishes "bad URL / malformed JSON" from "no net."
      final t = AppLocalizations.of(context);
      final duplicate =
          e is PluginRepoInvalidException &&
          e.cause is StateError &&
          (e.cause as StateError).message.contains('already uses this URL');
      setState(() {
        _adding = false;
        _error =
            connectionErrorMessage(context, e) ??
            (duplicate ? t.pluginReposDuplicateUrl : t.pluginReposAddFailed);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(
        widget.editing == null
            ? t.pluginReposAddDialogTitle
            : t.pluginReposEditDialogTitle,
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _controller,
            autofocus: true,
            keyboardType: TextInputType.url,
            decoration: InputDecoration(
              hintText: t.pluginReposAddDialogHint,
              prefixIcon: const Icon(Icons.link),
              errorText: _error,
            ),
            onSubmitted: (_) => _onAdd(),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: _adding ? null : () => Navigator.of(context).pop(),
          child: Text(t.pluginReposCancel),
        ),
        FilledButton(
          onPressed: _adding ? null : _onAdd,
          child: _adding
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: AdaptiveProgressIndicator(),
                )
              : Text(
                  widget.editing == null
                      ? t.pluginReposAddAction
                      : t.pluginReposSaveAction,
                ),
        ),
      ],
    );
  }
}
