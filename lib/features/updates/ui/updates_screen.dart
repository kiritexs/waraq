// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Updates tab — new chapters of library novels, Mihon-style.
//
// The feed (`updatesProvider`): chapters first fetched after their novel
// was added to the library, read and unread — a read one is dimmed, not
// removed, so marking something read never yanks a row from under the
// user. Grouped like History, with one pinned header per date bucket of
// when the chapter was fetched.
//
// What Mihon's Updates screen does, this does:
//   - long-press selects; then Select all / Invert, and the shared chapter
//     actions (read, unread, bookmark, download / remove);
//   - each row has the chapter's download control;
//   - the library update runs app-wide (`library_update_controller.dart`):
//     the refresh button becomes Stop while it runs, the subtitle counts
//     it, and leaving the tab does not lose it;
//   - Upcoming is one tap away;
//   - and, beyond Mihon, the last update's failures are a banner here that
//     opens the errors screen, instead of a text file in another app.

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/database/chapter_repository.dart';
import '../../../core/database/database_provider.dart';
import '../../../core/notifications/notification_routes.dart';
import '../../../core/settings/app_settings_service.dart';
import '../../../core/theme/spacing.dart';
import '../../../core/theme/theme_tokens.dart';
import '../../../core/utils/logger.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../widgets/adaptive/adaptive.dart';
import '../../../widgets/app_selection_bar.dart';
import '../../../widgets/app_toast.dart';
import '../../../widgets/chapter_selection_bars.dart';
import '../../../widgets/content_width.dart';
import '../../../widgets/date_groups.dart';
import '../../../widgets/error_state.dart';
import '../../../widgets/novel_cover.dart';
import '../../downloads/data/download_service.dart';
import '../../downloads/ui/chapter_download_button.dart';
import '../../downloads/ui/remove_downloads.dart';
import '../data/library_update_controller.dart';
import '../data/library_update_rules.dart';
import '../data/update_error_log.dart';
import '../data/updates_providers.dart';
import 'start_library_update.dart';
import '../../../core/utils/relative_time.dart';

class UpdatesScreen extends ConsumerStatefulWidget {
  const UpdatesScreen({super.key});

  @override
  ConsumerState<UpdatesScreen> createState() => _UpdatesScreenState();
}

class _UpdatesScreenState extends ConsumerState<UpdatesScreen> {
  final Set<int> _selected = <int>{};

  bool get _selecting => _selected.isNotEmpty;

  Future<void> _update() =>
      startLibraryUpdate(context, ref, const LibraryUpdateRequest.library());

  void _toggle(int chapterId) => setState(() {
    if (!_selected.remove(chapterId)) _selected.add(chapterId);
  });

  /// A pack picks all its chapters, or clears them when all are picked.
  void _togglePack(List<int> chapterIds) => setState(() {
    if (chapterIds.every(_selected.contains)) {
      _selected.removeAll(chapterIds);
    } else {
      _selected.addAll(chapterIds);
    }
  });

  void _exitSelection() {
    if (_selected.isEmpty) return;
    setState(_selected.clear);
  }

  Future<void> _markRead(bool isRead) {
    final ids = _selected.toList(growable: false);
    final db = ref.read(databaseProvider);
    _exitSelection();
    return _guarded(context, () => markChaptersRead(db, ids, isRead));
  }

  Future<void> _bookmark(bool isBookmarked) {
    final ids = _selected.toList(growable: false);
    final db = ref.read(databaseProvider);
    _exitSelection();
    return _guarded(
      context,
      () => markChaptersBookmarked(db, ids, isBookmarked),
    );
  }

  Future<void> _download(Map<int, DownloadStatus> statuses) {
    final ids = _selected
        .where((id) => statuses[id] != DownloadStatus.done)
        .toList(growable: false);
    final service = ref.read(downloadServiceProvider.future);
    _exitSelection();
    if (ids.isEmpty) return Future.value();
    return _guarded(context, () async => (await service).enqueueMany(ids));
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final asyncRows = ref.watch(updatesProvider);
    final rows = asyncRows.valueOrNull ?? const <UpdatesRow>[];
    final update = ref.watch(libraryUpdateControllerProvider);
    final statuses =
        ref.watch(downloadStatusesProvider).valueOrNull ??
        const <int, DownloadStatus>{};

    // A selected chapter that left the feed (its novel left the library)
    // must not keep the bar up over nothing.
    if (_selecting) {
      final live = {for (final r in rows) r.chapter.id};
      if (_selected.any((id) => !live.contains(id))) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          setState(() => _selected.removeWhere((id) => !live.contains(id)));
        });
      }
    }

    final selectedRows = [
      for (final r in rows)
        if (_selected.contains(r.chapter.id)) r,
    ];

    return PopScope(
      // While selecting, Back ends the selection rather than leaving.
      canPop: !_selecting,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _exitSelection();
      },
      child: Scaffold(
        appBar: _selecting
            ? AppSelectionTopBar(
                count: _selected.length,
                allSelected:
                    rows.isNotEmpty &&
                    rows.every((r) => _selected.contains(r.chapter.id)),
                onExit: _exitSelection,
                onSelectAll: () => setState(
                  () => _selected.addAll(rows.map((r) => r.chapter.id)),
                ),
                onInvert: () => setState(() {
                  final all = {for (final r in rows) r.chapter.id};
                  final inverted = all.difference(_selected);
                  _selected
                    ..clear()
                    ..addAll(inverted);
                }),
              )
            : _UpdatesAppBar(
                update: update,
                onUpdate: _update,
                textScaler: MediaQuery.textScalerOf(context),
              ),
        bottomNavigationBar: _selecting
            ? ChapterSelectionActionBar(
                allBookmarked:
                    selectedRows.isNotEmpty &&
                    selectedRows.every((r) => r.chapter.isBookmarked),
                allDownloaded:
                    selectedRows.isNotEmpty &&
                    selectedRows.every(
                      (r) => statuses[r.chapter.id] == DownloadStatus.done,
                    ),
                onMarkRead: () => _markRead(true),
                onMarkUnread: () => _markRead(false),
                onBookmark: _bookmark,
                onDownload: () => _download(statuses),
                onRemoveDownloads: () => _guarded(
                  context,
                  () => confirmAndRemoveDownloads(
                    context,
                    ref,
                    _selected.toList(growable: false),
                    onConfirmed: _exitSelection,
                  ),
                ),
              )
            : null,
        body: asyncRows.when(
          loading: () => const Center(child: AdaptiveProgressIndicator()),
          // The message by type only; the exception goes to the log.
          error: (e, _) => ErrorState(
            message: t.updatesLoadFailed,
            retryLabel: t.sourceDetailRetry,
            onRetry: () => ref.invalidate(updatesProvider),
          ),
          data: (rows) => RefreshIndicator.adaptive(
            onRefresh: _update,
            // Pull-to-refresh while selecting would start an update the
            // user did not mean to.
            notificationPredicate: (n) => !_selecting && n.depth == 0,
            child: _UpdatesList(
              rows: rows,
              statuses: statuses,
              selected: _selected,
              showErrors: !update.isRunning,
              onTap: (row) => _selecting
                  ? _toggle(row.chapter.id)
                  : context.push('/reader/${row.chapter.id}'),
              onLongPress: (row) => _toggle(row.chapter.id),
              onTogglePack: _togglePack,
            ),
          ),
        ),
      ),
    );
  }
}

/// The normal-mode app bar: title, what the library update is doing, and
/// Upcoming + update/stop.
class _UpdatesAppBar extends ConsumerWidget implements PreferredSizeWidget {
  const _UpdatesAppBar({
    required this.update,
    required this.onUpdate,
    required this.textScaler,
  });

  final LibraryUpdateState update;
  final Future<void> Function() onUpdate;
  final TextScaler textScaler;

  /// Height of the running update's progress line under the bar.
  static const double _progressHeight = 3;

  /// Two lines of text — the 22 sp title, the 12 sp subtitle — need more
  /// than the standard bar once the user scales text up; at 2x the
  /// subtitle ran into the progress line. Line heights are the font size
  /// x ~1.3, plus the 2 dp gap and 12 dp of breathing room.
  double get _toolbarHeight {
    final needed =
        textScaler.scale(22) * 1.3 + textScaler.scale(12) * 1.4 + 2 + 12;
    return needed > kToolbarHeight ? needed : kToolbarHeight;
  }

  @override
  Size get preferredSize => Size.fromHeight(
    _toolbarHeight + (update.isRunning ? _progressHeight : 0),
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final lastRefreshed = ref.watch(lastRefreshedAtProvider).valueOrNull;
    final failureSummary = ref.watch(updateFailuresSummaryProvider);
    final progress = update.progress;
    return AppBar(
      toolbarHeight: _toolbarHeight,
      titleSpacing: NavigationToolbar.kMiddleSpacing,
      title: _UpdatesAppBarTitle(
        subtitle: switch (progress) {
          null when lastRefreshed == null => t.updatesRefreshedNever,
          null => t.updatesRefreshedAgo(_formatAgo(context, lastRefreshed!)),
          _ when update.cancelling => t.libraryUpdateCancelling,
          LibraryUpdateProgress(total: 0) => t.libraryUpdateStarting,
          LibraryUpdateProgress(:final done, :final total) =>
            t.libraryUpdateProgress(done, total),
        },
      ),
      actions: [
        // The banner was dismissed but the list is still worth reaching:
        // a quiet way back to it, never a second warning.
        if (!update.isRunning &&
            (failureSummary?.failures.isNotEmpty ?? false) &&
            !failureSummary!.unseen)
          IconButton(
            icon: const Icon(Icons.sync_problem_outlined),
            tooltip: t.updateErrorsTitle,
            onPressed: () => context.push(kUpdateErrorsRoute),
          ),
        IconButton(
          icon: const Icon(Icons.calendar_month_outlined),
          tooltip: t.moreUpcoming,
          onPressed: () => context.push('/more/upcoming'),
        ),
        if (update.isRunning)
          IconButton(
            icon: const Icon(Icons.stop_circle_outlined),
            tooltip: t.libraryUpdateCancel,
            onPressed: update.cancelling
                ? null
                : () => ref
                      .read(libraryUpdateControllerProvider.notifier)
                      .cancel(),
          )
        else
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: t.updatesCheckNow,
            onPressed: onUpdate,
          ),
      ],
      bottom: progress == null
          ? null
          : PreferredSize(
              preferredSize: const Size.fromHeight(_progressHeight),
              child: LinearProgressIndicator(
                minHeight: _progressHeight,
                // Indeterminate until the update knows its size.
                value: progress.total == 0
                    ? null
                    : progress.done / progress.total,
              ),
            ),
    );
  }
}

class _UpdatesList extends ConsumerWidget {
  const _UpdatesList({
    required this.rows,
    required this.statuses,
    required this.selected,
    required this.showErrors,
    required this.onTap,
    required this.onLongPress,
    required this.onTogglePack,
  });

  final List<UpdatesRow> rows;
  final Map<int, DownloadStatus> statuses;
  final Set<int> selected;

  /// Hidden while an update runs — it is about to be replaced.
  final bool showErrors;
  final void Function(UpdatesRow row) onTap;
  final void Function(UpdatesRow row) onLongPress;
  final void Function(List<int> chapterIds) onTogglePack;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summary = showErrors
        ? ref.watch(updateFailuresSummaryProvider)
        : null;
    final failures = summary != null && summary.unseen
        ? summary.failures
        : const <UpdateFailure>[];
    final selecting = selected.isNotEmpty;
    final now = DateTime.now();
    // A bare AlwaysScrollable would swap iOS's bouncing physics for
    // Android's clamping; applying the platform's keeps both, and keeps
    // pull-to-refresh reachable on a short or empty list.
    final physics = const AlwaysScrollableScrollPhysics().applyTo(
      ScrollConfiguration.of(context).getScrollPhysics(context),
    );
    return ContentGutter(
      builder: (context, gutter) => CustomScrollView(
        physics: physics,
        slivers: [
          if (failures.isNotEmpty)
            SliverPadding(
              padding: EdgeInsets.symmetric(horizontal: gutter),
              sliver: SliverToBoxAdapter(
                child: _FailuresBanner(failures: failures),
              ),
            ),
          if (rows.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: EmptyState(
                icon: Icons.new_releases_outlined,
                title: AppLocalizations.of(context).updatesEmptyTitle,
                message: AppLocalizations.of(context).updatesEmptySubtitle,
              ),
            )
          else
            // Each day's rows grouped into packs once, not per row built.
            for (final (day, packs) in [
              for (final e in groupByDay(
                rows,
                // Non-null by the feed's filter; "now" defensively.
                (r) => r.chapter.dateFetch ?? now,
              ).entries)
                (e.key, _packsOf(e.value)),
            ]) ...[
              SliverPadding(
                padding: EdgeInsets.symmetric(horizontal: gutter),
                sliver: SliverToBoxAdapter(
                  child: DateGroupHeader(
                    label: dayLabel(context, day, now: now),
                  ),
                ),
              ),
              SliverPadding(
                padding: EdgeInsets.symmetric(horizontal: gutter),
                // One pack per novel inside the day: a novel's new
                // chapters fold into one row that opens to them, like a
                // novel in the download queue. A single chapter stays a
                // plain row.
                sliver: SliverList.builder(
                  itemCount: packs.length,
                  itemBuilder: (context, i) {
                    final pack = packs[i];
                    if (pack.length == 1) {
                      final row = pack.single;
                      return _UpdatesRowTile(
                        row: row,
                        status: statuses[row.chapter.id],
                        selected: selected.contains(row.chapter.id),
                        selecting: selecting,
                        onTap: () => onTap(row),
                        onLongPress: () => onLongPress(row),
                      );
                    }
                    return _UpdatesPack(
                      key: ValueKey(
                        'pack-${day.millisecondsSinceEpoch}-${pack.first.novel.id}',
                      ),
                      rows: pack,
                      statuses: statuses,
                      selected: selected,
                      selecting: selecting,
                      onTap: onTap,
                      onLongPress: onLongPress,
                      onTogglePack: onTogglePack,
                    );
                  },
                ),
              ),
            ],
          // Also clears the floating nav, whose height the shell exposes as
          // MediaQuery.padding.bottom.
          SliverToBoxAdapter(
            child: SizedBox(
              height: AppSpacing.lg + MediaQuery.paddingOf(context).bottom,
            ),
          ),
        ],
      ),
    );
  }
}

/// "N novels could not be checked" with a way to see them, or to put
/// the warning away until something else fails.
class _FailuresBanner extends ConsumerWidget {
  const _FailuresBanner({required this.failures});

  final List<UpdateFailure> failures;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    return MaterialBanner(
      backgroundColor: scheme.errorContainer,
      leading: Icon(
        Icons.sync_problem_outlined,
        color: scheme.onErrorContainer,
      ),
      content: Text(
        t.notificationSweepFailedBody(failures.length),
        style: TextStyle(color: scheme.onErrorContainer),
      ),
      actions: [
        TextButton(
          onPressed: () => unawaited(
            ref
                .read(appSettingsServiceProvider)
                .dismissUpdateFailures(failures)
                .catchError(
                  (Object e) => log.w('[updates] dismiss failed: $e'),
                ),
          ),
          child: Text(t.updatesDismissErrors),
        ),
        TextButton(
          onPressed: () => context.push(kUpdateErrorsRoute),
          child: Text(t.updatesViewErrors),
        ),
      ],
    );
  }
}

class _UpdatesRowTile extends StatelessWidget {
  const _UpdatesRowTile({
    required this.row,
    required this.status,
    required this.selected,
    required this.selecting,
    required this.onTap,
    required this.onLongPress,
    this.inPack = false,
  });

  /// One chapter of an opened pack: the pack already shows the cover and
  /// the novel, so the row is the chapter alone.
  final bool inPack;

  final UpdatesRow row;
  final DownloadStatus? status;
  final bool selected;
  final bool selecting;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final chapter = row.chapter;
    final read = chapter.isRead;
    // `onSurfaceVariant` for read rows, as Novel Details does: 5.1:1 and
    // 7.7:1, past WCAG AA, and still visibly dimmer than unread.
    final dim = read ? scheme.onSurfaceVariant : null;
    // No time on the row: the day's line above already says when, as in
    // Mihon, and the chapter name gets the room.
    final unreadMark = [
      if (!read) ...[
        // The unread mark is a SHAPE, not only a colour, and is named for
        // screen readers.
        Semantics(
          label: t.chapterFilterUnread,
          child: Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: scheme.primary,
              shape: BoxShape.circle,
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.xs + 2),
      ],
    ];
    Widget line(String value, TextStyle? style) => Row(
      children: [
        ...unreadMark,
        Flexible(
          child: Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: style,
          ),
        ),
      ],
    );

    return ListTile(
      selected: selected,
      selectedTileColor: AppTints.selected(scheme),
      // Under its pack, aligned with the pack's title, not its cover.
      contentPadding: inPack
          ? const EdgeInsetsDirectional.only(start: 72, end: AppSpacing.lg)
          : null,
      leading: inPack ? null : _CoverButton(row: row, enabled: !selecting),
      // In a pack the novel is above, so the row is the chapter alone.
      title: inPack
          ? line(chapter.name, text.bodyMedium?.copyWith(color: dim))
          : Text(
              row.novel.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: text.bodyLarge?.copyWith(color: dim),
            ),
      subtitle: inPack
          ? null
          : line(
              chapter.name,
              text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
            ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (chapter.isBookmarked)
            Icon(
              Icons.bookmark,
              color: scheme.primary,
              size: 20,
              semanticLabel: t.chapterFilterBookmarked,
            ),
          // While selecting, the download control's slot shows the
          // selection mark instead (it would fight tap-to-select).
          if (selecting)
            SelectionMark(selected: selected)
          else
            _RowDownloadButton(chapterId: chapter.id, status: status),
        ],
      ),
      onTap: onTap,
      onLongPress: onLongPress,
    );
  }
}

/// [rows] of one day grouped by novel, in the order the feed lists them.
List<List<UpdatesRow>> _packsOf(List<UpdatesRow> rows) {
  final byNovel = <int, List<UpdatesRow>>{};
  for (final r in rows) {
    byNovel.putIfAbsent(r.novel.id, () => []).add(r);
  }
  return byNovel.values.toList(growable: false);
}

/// A novel's new chapters of one day, folded into one row — cover, title,
/// "12 new chapters" — that opens to them, like a novel in the download
/// queue. Downloads the lot in one tap; while selecting, picks the lot.
class _UpdatesPack extends ConsumerStatefulWidget {
  const _UpdatesPack({
    super.key,
    required this.rows,
    required this.statuses,
    required this.selected,
    required this.selecting,
    required this.onTap,
    required this.onLongPress,
    required this.onTogglePack,
  });

  final List<UpdatesRow> rows;
  final Map<int, DownloadStatus> statuses;
  final Set<int> selected;
  final bool selecting;
  final void Function(UpdatesRow row) onTap;
  final void Function(UpdatesRow row) onLongPress;
  final void Function(List<int> chapterIds) onTogglePack;

  @override
  ConsumerState<_UpdatesPack> createState() => _UpdatesPackState();
}

class _UpdatesPackState extends ConsumerState<_UpdatesPack> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final rows = widget.rows;
    final ids = [for (final r in rows) r.chapter.id];
    final anyUnread = rows.any((r) => !r.chapter.isRead);
    final allPicked = ids.every(widget.selected.contains);
    // Chapters with nothing on disk yet: what the pack's download fetches.
    final toDownload = [
      for (final r in rows)
        if (switch (widget.statuses[r.chapter.id]) {
          null || DownloadStatus.failed || DownloadStatus.cancelled => true,
          _ => false,
        })
          r.chapter.id,
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          expanded: _expanded,
          child: ListTile(
            selected: widget.selecting && allPicked,
            selectedTileColor: AppTints.selected(scheme),
            leading: _CoverButton(row: rows.first, enabled: !widget.selecting),
            title: Text(
              rows.first.novel.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: text.bodyLarge?.copyWith(
                color: anyUnread ? null : scheme.onSurfaceVariant,
              ),
            ),
            subtitle: Row(
              children: [
                if (anyUnread) ...[
                  Semantics(
                    label: t.chapterFilterUnread,
                    child: Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: scheme.primary,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs + 2),
                ],
                Flexible(
                  child: Text(
                    t.updatesPackCount(rows.length),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: text.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
            trailing: widget.selecting
                ? SelectionMark(selected: allPicked)
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (toDownload.isNotEmpty)
                        IconButton(
                          icon: const Icon(Icons.download_outlined),
                          color: scheme.onSurfaceVariant,
                          tooltip: t.updatesPackDownload,
                          onPressed: () => _guarded(
                            context,
                            () async => (await ref.read(
                              downloadServiceProvider.future,
                            )).enqueueMany(toDownload),
                          ),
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
            onTap: widget.selecting
                ? () => widget.onTogglePack(ids)
                : () => setState(() => _expanded = !_expanded),
            onLongPress: () => widget.onTogglePack(ids),
          ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: _expanded
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final row in rows)
                      _UpdatesRowTile(
                        row: row,
                        status: widget.statuses[row.chapter.id],
                        selected: widget.selected.contains(row.chapter.id),
                        selecting: widget.selecting,
                        inPack: true,
                        onTap: () => widget.onTap(row),
                        onLongPress: () => widget.onLongPress(row),
                      ),
                  ],
                )
              : const SizedBox.shrink(),
        ),
      ],
    );
  }
}

/// The novel's cover; tapping it opens the novel — the row itself opens
/// the chapter.
class _CoverButton extends StatelessWidget {
  const _CoverButton({required this.row, required this.enabled});

  final UpdatesRow row;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final cover = SizedBox(
      width: 44,
      child: AspectRatio(
        aspectRatio: 3 / 4,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.card / 2),
          child: NovelCover(
            coverUrl: row.novel.coverUrl,
            title: row.novel.title,
            novelId: row.novel.id,
            memCacheWidth: 120,
          ),
        ),
      ),
    );
    // The 44 dp cover sits in a 48 dp slot either way, so the row does not
    // shift when selection mode switches the tap off — and the tap target
    // meets the 48 dp floor.
    final slot = SizedBox(
      width: kMinInteractiveDimension,
      child: Center(child: cover),
    );
    if (!enabled) return slot;
    return Semantics(
      button: true,
      label: row.novel.title,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.card / 2),
        onTap: () => context.push('/novel/${row.novel.id}'),
        child: slot,
      ),
    );
  }
}

class _RowDownloadButton extends ConsumerWidget {
  const _RowDownloadButton({required this.chapterId, required this.status});

  final int chapterId;
  final DownloadStatus? status;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    Future<DownloadService> service() =>
        ref.read(downloadServiceProvider.future);
    return ChapterDownloadButton(
      status: status,
      onDownload: () =>
          _guarded(context, () async => (await service()).enqueue(chapterId)),
      onCancel: () =>
          _guarded(context, () async => (await service()).cancel(chapterId)),
      onRetry: () =>
          _guarded(context, () async => (await service()).retry(chapterId)),
      onRemove: () => _guarded(
        context,
        () => confirmAndRemoveDownloads(context, ref, [chapterId]),
      ),
    );
  }
}

/// A chapter is "NEW" when it has a `dateUpload`, a previous refresh was
/// recorded, and `dateUpload` is strictly after that baseline. Retained
/// (and unit-tested) as a pure helper; the feed shows only post-add
/// chapters, so no per-row pill is rendered.
bool isChapterNew(UpdatesRow row, DateTime? previousRefreshedAt) {
  final upload = row.chapter.dateUpload;
  if (upload == null || previousRefreshedAt == null) return false;
  return upload.isAfter(previousRefreshedAt);
}

class _UpdatesAppBarTitle extends StatelessWidget {
  const _UpdatesAppBarTitle({required this.subtitle});

  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(t.tabUpdates, maxLines: 1, overflow: TextOverflow.ellipsis),
        const SizedBox(height: 2),
        Text(
          subtitle,
          // One line: the bar's height is computed for one.
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: scheme.onSurfaceVariant,
            fontWeight: FontWeight.w400,
          ),
        ),
      ],
    );
  }
}

/// Relative-time formatter shared by the AppBar subtitle and the rows.
/// Localised "just now"; units stay numeric.
String _formatAgo(BuildContext context, DateTime when) => compactAgo(
  context,
  when,
  justNow: AppLocalizations.of(context).updatesRefreshedJustNow,
);

/// Runs a chapter action, telling the user if it failed instead of
/// dropping the error. The messenger is taken up front: the action runs
/// after selection mode has already closed.
Future<void> _guarded(
  BuildContext context,
  Future<void> Function() action,
) async {
  final messenger = ScaffoldMessenger.maybeOf(context);
  final failed = AppLocalizations.of(context).updatesActionFailed;
  try {
    await action();
  } catch (e, st) {
    log.e('[updates] chapter action failed', error: e, stackTrace: st);
    messenger?.showErrorToast(failed);
  }
}
