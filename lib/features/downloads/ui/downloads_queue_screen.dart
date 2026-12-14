// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Downloads Queue screen — `/more/downloads`.
//
// Inspector for the chapter download queue. Streams every row from the
// `downloads` table (joined with chapters + novels for display context):
//
//   In progress — one row per NOVEL with chapters still downloading,
//                 waiting or paused: "12 of 40 chapters", a progress
//                 ring around its pause / resume button, and cancel
//                 (UI/UX batch 2, decision 6; grouping in
//                 download_queue_groups.dart)
//   Failed → Cancelled → Completed — by novel, expandable, as before
//
// Each row has a per-row action chosen by status (Cancel / Retry /
// Remove). AppBar "Clear completed" sweeps every `done` row in one
// batch. No bulk multi-select / sort menu / filter chips yet — the
// list is short for most users and a full inspector can land later.

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/database/database.dart' show NovelEntity;
import '../../../core/theme/spacing.dart';
import '../../../core/theme/theme_tokens.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../widgets/adaptive/adaptive.dart';
import '../../../widgets/app_panel.dart';
import '../../../widgets/content_width.dart';
import '../../../widgets/error_state.dart';
import '../../../widgets/novel_cover.dart';
import '../../../core/utils/logger.dart';
import '../../../widgets/app_toast.dart';
import '../../../widgets/progress_ring_button.dart';
import '../data/download_queue_groups.dart';
import '../data/download_service.dart';
import '../../../widgets/app_sheet/app_sheets.dart';

class DownloadsQueueScreen extends ConsumerWidget {
  const DownloadsQueueScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final asyncRows = ref.watch(downloadQueueRowsProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(t.downloadsQueueTitle),
        actions: [
          asyncRows.maybeWhen(
            data: (rows) {
              final completed = rows
                  .where(
                    (r) =>
                        DownloadStatus.fromKey(r.download.status) ==
                        DownloadStatus.done,
                  )
                  .length;
              if (completed == 0) return const SizedBox.shrink();
              return IconButton(
                icon: const Icon(Icons.cleaning_services_outlined),
                tooltip: t.downloadsClearCompleted,
                onPressed: () => _confirmClearCompleted(context, ref, rows),
              );
            },
            orElse: () => const SizedBox.shrink(),
          ),
        ],
      ),
      body: asyncRows.when(
        loading: () => const Center(child: AdaptiveProgressIndicator()),
        error: (e, _) => ErrorState(
          message: t.downloadsLoadFailed,
          details: e.toString(),
          retryLabel: t.sourceDetailRetry,
          onRetry: () => ref.invalidate(downloadQueueRowsProvider),
        ),
        data: (rows) {
          if (rows.isEmpty) return const _DownloadsEmptyState();
          return _DownloadsBuckets(rows: rows);
        },
      ),
    );
  }

  Future<void> _confirmClearCompleted(
    BuildContext context,
    WidgetRef ref,
    List<DownloadQueueRow> rows,
  ) async {
    final t = AppLocalizations.of(context);
    final confirmed = await confirmPermanentAction(
      context: context,
      title: t.downloadsClearCompletedConfirmTitle,
      message: t.downloadsClearCompletedConfirmBody,
      confirmLabel: t.downloadsClearCompleted,
      icon: Icons.delete_sweep_outlined,
    );
    if (!confirmed) return;
    final svc = await ref.read(downloadServiceProvider.future);
    for (final row in rows) {
      if (DownloadStatus.fromKey(row.download.status) == DownloadStatus.done) {
        await svc.remove(row.chapter.id);
      }
    }
  }
}

class _DownloadsBuckets extends StatelessWidget {
  const _DownloadsBuckets({required this.rows});

  final List<DownloadQueueRow> rows;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final view = groupDownloadQueue(rows);
    // Live work first, then the dead ends, then what is finished.
    final rest = [
      (DownloadStatus.failed, view.failed),
      (DownloadStatus.cancelled, view.cancelled),
      (DownloadStatus.done, view.finished),
    ];
    return ContentGutter(
      builder: (context, gutter) => ListView(
        padding: EdgeInsets.symmetric(
          horizontal: gutter + AppSpacing.lg,
          vertical: AppSpacing.md,
        ),
        children: [
          if (view.active.isNotEmpty) ...[
            AppSectionHeader(
              '${t.downloadsSectionActive} · ${view.active.length}',
            ),
            AppPanel(
              children: [
                for (final g in view.active)
                  // Keyed by novel so the expand state stays with it as
                  // the stream re-emits and the order shifts.
                  _ActiveNovelRow(key: ValueKey(g.novel.id), group: g),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
          ],
          for (final (status, list) in rest)
            if (list.isNotEmpty) ...[
              _StatusSection(status: status, rows: list, t: t),
              const SizedBox(height: AppSpacing.lg),
            ],
        ],
      ),
    );
  }
}

/// A novel with chapters left to download: its progress in words and as
/// a ring around pause / resume, and cancel. Tapping the row lists the
/// chapters still to come, each with its own action.
class _ActiveNovelRow extends ConsumerStatefulWidget {
  const _ActiveNovelRow({super.key, required this.group});

  final NovelQueueGroup group;

  @override
  ConsumerState<_ActiveNovelRow> createState() => _ActiveNovelRowState();
}

class _ActiveNovelRowState extends ConsumerState<_ActiveNovelRow> {
  bool _expanded = false;

  /// True while a pause / resume / cancel runs over the novel's chapters:
  /// both buttons wait, so a second tap can't start a second pass.
  bool _busy = false;

  /// Runs [action] on every remaining chapter of the novel; a failure
  /// says so instead of vanishing from a tap handler. Returns the ids it
  /// acted on (empty when it failed or was already running).
  Future<List<int>> _forEachPending(
    Future<void> Function(DownloadService svc, int chapterId) action,
  ) async {
    if (_busy) return const [];
    final messenger = ScaffoldMessenger.maybeOf(context);
    final t = AppLocalizations.of(context);
    final ids = [for (final r in widget.group.pending) r.chapter.id];
    setState(() => _busy = true);
    try {
      final svc = await ref.read(downloadServiceProvider.future);
      for (final id in ids) {
        await action(svc, id);
      }
      return ids;
    } catch (e) {
      log.w('[downloads] novel action failed: $e');
      messenger?.showErrorToast(t.downloadsActionFailed);
      return const [];
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Cancel acts at once, with Undo — the chapters can be queued again,
  /// so it doesn't ask.
  Future<void> _cancel() async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    final t = AppLocalizations.of(context);
    final service = ref.read(downloadServiceProvider.future);
    final ids = await _forEachPending((svc, id) => svc.cancel(id));
    if (ids.isEmpty) return;
    messenger?.showUndoToast(
      t.downloadsNovelCancelled,
      undoLabel: t.commonUndo,
      onUndo: () async {
        try {
          final svc = await service;
          for (final id in ids) {
            await svc.retry(id);
          }
        } catch (e) {
          log.w('[downloads] undo cancel failed: $e');
          messenger.showErrorToast(t.downloadsActionFailed);
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final g = widget.group;
    final paused = g.state == NovelQueueState.paused;
    final words = switch (g.state) {
      NovelQueueState.downloading => t.downloadsProgress(g.done, g.total),
      NovelQueueState.waiting => t.downloadsWaitingProgress(g.done, g.total),
      NovelQueueState.paused => t.downloadsPausedProgress(g.done, g.total),
    };
    // Spins while a chapter is in flight and none has landed yet — a
    // determinate ring at zero would look stuck (Mihon does the same).
    final ring = g.state == NovelQueueState.downloading && g.done == 0
        ? null
        : g.fraction;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          expanded: _expanded,
          child: InkWell(
            onTap: () => setState(() => _expanded = !_expanded),
            child: Padding(
              padding: const EdgeInsetsDirectional.only(
                start: AppSpacing.lg,
                end: AppSpacing.xs,
                top: AppSpacing.sm,
                bottom: AppSpacing.sm,
              ),
              child: Row(
                children: [
                  _QueueCover(novel: g.novel),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          g.novel.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodyLarge
                              ?.copyWith(fontWeight: FontWeight.w500),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          words,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: scheme.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                  ProgressRingButton(
                    value: ring,
                    paused: paused,
                    icon: paused
                        ? Icons.play_arrow_rounded
                        : Icons.pause_rounded,
                    tooltip: paused
                        ? t.downloadsBulkResumeTooltip
                        : t.downloadsBulkPauseTooltip,
                    onPressed: _busy
                        ? null
                        : () => _forEachPending(
                            (svc, id) =>
                                paused ? svc.resume(id) : svc.pause(id),
                          ),
                  ),
                  // As the board (6C): a 20 dp ✕ right after the ring,
                  // and no chevron — the row still opens to its chapters
                  // on a tap, and says so to screen readers (expanded).
                  IconButton(
                    icon: const Icon(Icons.close_rounded, size: 20),
                    color: scheme.onSurfaceVariant,
                    tooltip: t.downloadsBulkCancelTooltip,
                    onPressed: _busy ? null : _cancel,
                  ),
                ],
              ),
            ),
          ),
        ),
        _ExpandedChapters(expanded: _expanded, rows: g.pending),
      ],
    );
  }
}

/// One status section — groups its rows by parent novel so each novel
/// becomes a single expandable card. Section header shows the bucket
/// label + the novel count (not chapter count) so users see "how many
/// books are stuck" not "how many chapter files are pending".
class _StatusSection extends StatelessWidget {
  const _StatusSection({
    required this.status,
    required this.rows,
    required this.t,
  });

  final DownloadStatus status;
  final List<DownloadQueueRow> rows;
  final AppLocalizations t;

  @override
  Widget build(BuildContext context) {
    final byNovel = _groupByNovel(rows);
    final novelIds = byNovel.keys.toList();
    final label = switch (status) {
      DownloadStatus.downloading => t.downloadsSectionDownloading,
      DownloadStatus.queued => t.downloadsSectionQueued,
      DownloadStatus.paused => t.downloadsSectionPaused,
      DownloadStatus.failed => t.downloadsSectionFailed,
      DownloadStatus.cancelled => t.downloadsSectionCancelled,
      DownloadStatus.done => t.downloadsSectionDone,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppSectionHeader('$label · ${novelIds.length}'),
        AppPanel(
          children: [
            for (final novelId in novelIds)
              // Key by novelId so the per-group expand state stays glued
              // to its novel when the live stream re-emits and reorders
              // (a completed download shifting buckets would otherwise
              // make the wrong card appear expanded).
              _NovelGroup(
                key: ValueKey(novelId),
                status: status,
                rows: byNovel[novelId]!,
              ),
          ],
        ),
      ],
    );
  }

  Map<int, List<DownloadQueueRow>> _groupByNovel(List<DownloadQueueRow> rows) {
    final map = <int, List<DownloadQueueRow>>{};
    for (final row in rows) {
      map.putIfAbsent(row.novel.id, () => []).add(row);
    }
    return map;
  }
}

/// Single novel within a status bucket — cover + title + chapter count
/// in the header row; tapping the header expands an indented list of
/// the chapter rows belonging to this novel in this status. Each
/// chapter row still has its per-row action (cancel / retry / remove).
class _NovelGroup extends ConsumerStatefulWidget {
  const _NovelGroup({super.key, required this.status, required this.rows});

  final DownloadStatus status;
  final List<DownloadQueueRow> rows;

  @override
  ConsumerState<_NovelGroup> createState() => _NovelGroupState();
}

class _NovelGroupState extends ConsumerState<_NovelGroup>
    with SingleTickerProviderStateMixin {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final novel = widget.rows.first.novel;
    final count = widget.rows.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InkWell(
          onTap: () => setState(() => _expanded = !_expanded),
          child: Padding(
            padding: const EdgeInsetsDirectional.only(
              start: AppSpacing.lg,
              end: AppSpacing.sm,
              top: 14,
              bottom: 14,
            ),
            child: Row(
              children: [
                _QueueCover(novel: novel),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        novel.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        t.downloadsChapterCount(count),
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                _BulkActionButton(
                  status: widget.status,
                  rows: widget.rows,
                  scheme: scheme,
                  t: t,
                ),
                AnimatedRotation(
                  turns: _expanded ? 0.25 : 0,
                  duration: const Duration(milliseconds: 200),
                  curve: Curves.easeOutCubic,
                  child: Icon(
                    Icons.chevron_right,
                    size: 20,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
        _ExpandedChapters(expanded: _expanded, rows: widget.rows),
      ],
    );
  }
}

/// Bulk action icon at the trailing end of each novel header row. The
/// icon + behaviour are picked from the bucket the novel sits in:
///
///   - `done`                       → delete-all (confirmed)
///   - `downloading` / `queued`     → cancel-all
///   - `failed` / `cancelled`       → retry-all
class _BulkActionButton extends ConsumerWidget {
  const _BulkActionButton({
    required this.status,
    required this.rows,
    required this.scheme,
    required this.t,
  });

  final DownloadStatus status;
  final List<DownloadQueueRow> rows;
  final ColorScheme scheme;
  final AppLocalizations t;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    switch (status) {
      case DownloadStatus.done:
        return IconButton(
          icon: const Icon(Icons.delete_outline),
          iconSize: 20,
          tooltip: t.downloadsBulkDeleteTooltip,
          color: scheme.error,
          onPressed: () => _deleteAll(context, ref),
        );
      case DownloadStatus.downloading:
      case DownloadStatus.queued:
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              icon: const Icon(Icons.pause_circle_outline),
              iconSize: 20,
              tooltip: t.downloadsBulkPauseTooltip,
              color: scheme.onSurfaceVariant,
              onPressed: () => _pauseAll(ref),
            ),
            IconButton(
              icon: const Icon(Icons.stop_circle_outlined),
              iconSize: 20,
              tooltip: t.downloadsBulkCancelTooltip,
              color: scheme.onSurfaceVariant,
              onPressed: () => _cancelAll(ref),
            ),
          ],
        );
      case DownloadStatus.paused:
        return IconButton(
          icon: const Icon(Icons.play_circle_outline),
          iconSize: 20,
          tooltip: t.downloadsBulkResumeTooltip,
          color: scheme.onSurfaceVariant,
          onPressed: () => _resumeAll(ref),
        );
      case DownloadStatus.failed:
      case DownloadStatus.cancelled:
        // TWO actions here, unlike the other buckets. These rows are the
        // only ones holding nothing on disk, and retry was their only
        // affordance — so a cancelled download had no way off the list
        // except to run it again.
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              icon: const Icon(Icons.refresh),
              iconSize: 20,
              tooltip: t.downloadsBulkRetryTooltip,
              color: scheme.onSurfaceVariant,
              onPressed: () => _retryAll(ref),
            ),
            IconButton(
              icon: const Icon(Icons.playlist_remove),
              iconSize: 20,
              tooltip: t.downloadsBulkRemoveEntries,
              color: scheme.onSurfaceVariant,
              // No confirm, unlike delete-all above: there is no file to
              // lose, so this drops list entries and nothing else.
              onPressed: () => _removeAll(ref),
            ),
          ],
        );
    }
  }

  Future<void> _removeAll(WidgetRef ref) async {
    final svc = await ref.read(downloadServiceProvider.future);
    for (final row in rows) {
      await svc.remove(row.chapter.id);
    }
  }

  Future<void> _deleteAll(BuildContext context, WidgetRef ref) async {
    final confirmed = await confirmPermanentAction(
      context: context,
      title: t.downloadsBulkDeleteConfirmTitle,
      message: t.downloadsBulkDeleteConfirmBody(rows.first.novel.title),
      confirmLabel: t.chapterDownloadRemove,
      icon: Icons.delete_outline,
    );
    if (!confirmed) return;
    final svc = await ref.read(downloadServiceProvider.future);
    for (final row in rows) {
      await svc.remove(row.chapter.id);
    }
  }

  Future<void> _pauseAll(WidgetRef ref) async {
    final svc = await ref.read(downloadServiceProvider.future);
    for (final row in rows) {
      await svc.pause(row.chapter.id);
    }
  }

  Future<void> _resumeAll(WidgetRef ref) async {
    final svc = await ref.read(downloadServiceProvider.future);
    for (final row in rows) {
      await svc.resume(row.chapter.id);
    }
  }

  Future<void> _cancelAll(WidgetRef ref) async {
    final svc = await ref.read(downloadServiceProvider.future);
    for (final row in rows) {
      await svc.cancel(row.chapter.id);
    }
  }

  Future<void> _retryAll(WidgetRef ref) async {
    final svc = await ref.read(downloadServiceProvider.future);
    for (final row in rows) {
      await svc.retry(row.chapter.id);
    }
  }
}

/// Chapter row inside an expanded novel group. Renders the chapter
/// name + (for failed rows) the error message + the per-status action
/// button. Tapping the row body opens the chapter in the reader so
/// users can spot-check a download.
class _ChapterDownloadRow extends ConsumerWidget {
  const _ChapterDownloadRow({required this.row});

  final DownloadQueueRow row;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final status = DownloadStatus.fromKey(row.download.status);
    final subtitle =
        (status == DownloadStatus.failed && row.download.error != null)
        ? row.download.error
        : null;
    return InkWell(
      onTap: () => context.push('/reader/${row.chapter.id}'),
      child: Padding(
        // Indent past the cover thumb above so the visual hierarchy
        // matches the group header.
        padding: const EdgeInsetsDirectional.fromSTEB(
          64,
          10,
          AppSpacing.lg,
          10,
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    row.chapter.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(
                        context,
                      ).textTheme.bodySmall?.copyWith(color: scheme.error),
                    ),
                  ],
                ],
              ),
            ),
            _RowAction(row: row, status: status, scheme: scheme, t: t),
          ],
        ),
      ),
    );
  }
}

class _RowAction extends ConsumerWidget {
  const _RowAction({
    required this.row,
    required this.status,
    required this.scheme,
    required this.t,
  });

  final DownloadQueueRow row;
  final DownloadStatus status;
  final ColorScheme scheme;
  final AppLocalizations t;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    switch (status) {
      case DownloadStatus.downloading:
        return IconButton(
          icon: const SizedBox(
            width: 14,
            height: 14,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
          tooltip: t.chapterDownloadDownloading,
          onPressed: () => _cancel(ref),
        );
      case DownloadStatus.queued:
        return IconButton(
          icon: const Icon(Icons.close),
          tooltip: t.chapterDownloadQueued,
          color: scheme.onSurfaceVariant,
          onPressed: () => _cancel(ref),
        );
      case DownloadStatus.paused:
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              icon: const Icon(Icons.play_arrow),
              tooltip: t.chapterDownloadResume,
              color: scheme.primary,
              onPressed: () => _resume(ref),
            ),
            IconButton(
              icon: const Icon(Icons.close),
              tooltip: t.downloadsRemoveEntry,
              color: scheme.onSurfaceVariant,
              onPressed: () => _removeEntry(ref),
            ),
          ],
        );
      // Retry AND remove. Neither state has a file, so removing is just
      // dropping the entry -- and without it a cancelled row was stuck on
      // the list permanently, since retry was the only thing offered.
      case DownloadStatus.failed:
        return _retryOrRemove(context, ref, retryColor: scheme.error);
      case DownloadStatus.cancelled:
        return _retryOrRemove(
          context,
          ref,
          retryColor: scheme.onSurfaceVariant,
        );
      case DownloadStatus.done:
        return IconButton(
          icon: const Icon(Icons.delete_outline),
          tooltip: t.chapterDownloadRemove,
          color: scheme.onSurfaceVariant,
          onPressed: () => _remove(context, ref),
        );
    }
  }

  Widget _retryOrRemove(
    BuildContext context,
    WidgetRef ref, {
    required Color retryColor,
  }) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          icon: const Icon(Icons.refresh),
          tooltip: t.chapterDownloadRetry,
          color: retryColor,
          onPressed: () => _retry(ref),
        ),
        IconButton(
          icon: const Icon(Icons.close),
          tooltip: t.downloadsRemoveEntry,
          color: scheme.onSurfaceVariant,
          // Straight through, no confirm: `_remove` below asks first
          // because it destroys a downloaded file. There is none here.
          onPressed: () => _removeEntry(ref),
        ),
      ],
    );
  }

  Future<void> _removeEntry(WidgetRef ref) async {
    final svc = await ref.read(downloadServiceProvider.future);
    await svc.remove(row.chapter.id);
  }

  Future<void> _cancel(WidgetRef ref) async {
    final svc = await ref.read(downloadServiceProvider.future);
    await svc.cancel(row.chapter.id);
  }

  Future<void> _resume(WidgetRef ref) async {
    final svc = await ref.read(downloadServiceProvider.future);
    await svc.resume(row.chapter.id);
  }

  Future<void> _retry(WidgetRef ref) async {
    final svc = await ref.read(downloadServiceProvider.future);
    await svc.retry(row.chapter.id);
  }

  Future<void> _remove(BuildContext context, WidgetRef ref) async {
    final confirmed = await confirmPermanentAction(
      context: context,
      title: t.chapterDownloadRemoveConfirmTitle,
      message: t.chapterDownloadRemoveConfirmBody,
      confirmLabel: t.chapterDownloadRemove,
      icon: Icons.delete_outline,
    );
    if (!confirmed) return;
    final svc = await ref.read(downloadServiceProvider.future);
    await svc.remove(row.chapter.id);
  }
}

class _DownloadsEmptyState extends StatelessWidget {
  const _DownloadsEmptyState();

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
              Icons.cloud_download_outlined,
              size: 64,
              color: scheme.onSurfaceVariant.withValues(alpha: 0.5),
            ),
            const SizedBox(height: AppSpacing.lg),
            Text(
              t.downloadsEmptyTitle,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              t.downloadsEmptyBody,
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

/// A novel's cover as the queue shows it, beside its title.
class _QueueCover extends StatelessWidget {
  const _QueueCover({required this.novel});

  final NovelEntity novel;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 36,
      child: AspectRatio(
        aspectRatio: 3 / 4,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.card / 2),
          child: NovelCover(
            coverUrl: novel.coverUrl,
            title: novel.title,
            novelId: novel.id,
            memCacheWidth: 96,
          ),
        ),
      ),
    );
  }
}

/// The chapter rows under a novel's row, shown while it is expanded.
class _ExpandedChapters extends StatelessWidget {
  const _ExpandedChapters({required this.expanded, required this.rows});

  final bool expanded;
  final List<DownloadQueueRow> rows;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AnimatedSize(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: expanded
          ? Container(
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHigh.withValues(alpha: 0.5),
                border: Border(
                  top: BorderSide(color: scheme.outlineVariant, width: 0.5),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final row in rows) _ChapterDownloadRow(row: row),
                ],
              ),
            )
          : const SizedBox.shrink(),
    );
  }
}
