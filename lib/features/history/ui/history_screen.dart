// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// History tab — Phase 4.5.
//
// Watches `historyEntriesProvider` (Drift stream of `history_entries`
// joined with `chapters` + `novels`, ordered by `readAt` desc). Renders
// entries grouped by day — one quiet line per day (Today, Yesterday,
// the weekday, then the date; `date_groups.dart`) — with a small cover
// thumb + novel title + chapter name + the time it was read. Tap → push
// `/reader/:chapterId`.
//
// Removing has two scopes: the CHAPTER's entry, so the row falls back to
// whatever was read before it, or the NOVEL's history entirely. Both are
// undoable from the toast.
//
// Reaching them: each row's ⋮ menu names both scopes in words; a swipe
// is a shortcut for the common one (this entry) only; screen readers get
// both as actions on the row. The menu is not garnish — a swipe is
// invisible until attempted, unusable with a screen reader, and WCAG
// 2.5.1 requires a single-pointer alternative to a path-based gesture.
// All routes call the same handlers so they cannot diverge.
//
// AppBar action: "Clear history" with adaptive destructive confirm.
// Every removal here — swipe or Clear — wipes `history_entries` rows
// only, and does NOT touch `chapters.isRead` / `lastReadAt`, so the
// user's reading state survives clearing the feed.

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/semantics.dart' show CustomSemanticsAction;
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/database/database.dart' show HistoryEntity;
import '../../../core/theme/spacing.dart';
import '../../../core/utils/logger.dart';
import '../../../core/theme/theme_tokens.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../widgets/adaptive/adaptive.dart';
import '../../../widgets/app_toast.dart';
import '../../../widgets/content_width.dart';
import '../../../widgets/date_groups.dart';
import '../../../widgets/error_state.dart';
import '../../../widgets/novel_cover.dart';
import '../../../widgets/app_selection_bar.dart';
import '../../../widgets/menu_item_row.dart';
import '../../../widgets/swipe_reveal.dart';
import '../data/history_providers.dart';
import '../../../core/utils/relative_time.dart';

/// History entry ids currently picked. Empty means "not selecting".
///
/// Selection exists because the per-row buttons only scale to one row.
/// Clearing three novels out of the feed meant six taps and six
/// confirmations, or the AppBar's Clear-everything — there was nothing
/// in between, which is the gap this closes.
final historySelectionProvider = StateProvider<Set<int>>((ref) => const {});

/// What a removal from the selection bar acts on — each scope is its own
/// worded action on the bar, so the choice is made at the moment it is
/// taken and nothing stays armed for the next selection.
enum HistoryRemoveScope { chapters, novels }

/// Leaves selection mode, scope included.
///
/// One function rather than two assignments at each exit: the scope is
/// destructive and sticky if forgotten, and there are three ways out
/// (X, back, and finishing a removal).
void exitHistorySelection(WidgetRef ref) {
  ref.read(historySelectionProvider.notifier).state = const {};
}

class HistoryScreen extends ConsumerWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final asyncEntries = ref.watch(historyEntriesProvider);
    final selected = ref.watch(historySelectionProvider);
    final selecting = selected.isNotEmpty;

    // A selected entry can leave the feed while the mode is open: the
    // feed shows the LATEST entry per novel, so reading another chapter
    // of a selected novel inserts a new row and hides the one that was
    // picked. Left alone, the count says "1 selected" with nothing
    // ticked, and novel-scope Remove resolves to no novels at all and
    // silently does nothing. Pruned after the frame, because this runs
    // during build and must not write to a provider synchronously.
    if (selecting) {
      final live = asyncEntries.valueOrNull;
      if (live != null) {
        final present = {for (final r in live) r.history.id};
        if (!present.containsAll(selected)) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            // The tab can be gone by the next frame.
            if (!context.mounted) return;
            final still = ref.read(historySelectionProvider);
            final pruned = still.intersection(present);
            if (pruned.length == still.length) return;
            if (pruned.isEmpty) {
              exitHistorySelection(ref);
            } else {
              ref.read(historySelectionProvider.notifier).state = pruned;
            }
          });
        }
      }
    }

    return PopScope(
      // While selecting, back means "stop selecting" — not "leave the
      // tab". Anything else and the user loses the selection AND the
      // screen, which is two surprises for one press.
      canPop: !selecting,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        exitHistorySelection(ref);
      },
      child: Scaffold(
        appBar: selecting
            ? _SelectionAppBar(selected: selected)
            : AppBar(
                title: Text(t.tabHistory),
                actions: [
                  asyncEntries.maybeWhen(
                    data: (entries) => entries.isEmpty
                        ? const SizedBox.shrink()
                        : IconButton(
                            icon: const Icon(Icons.delete_sweep_outlined),
                            tooltip: t.historyClearAll,
                            onPressed: () => _clearAll(context, ref),
                          ),
                    orElse: () => const SizedBox.shrink(),
                  ),
                ],
              ),
        bottomNavigationBar: selecting
            ? _SelectionActionBar(selected: selected)
            : null,
        body: asyncEntries.when(
          loading: () => const Center(child: AdaptiveProgressIndicator()),
          error: (e, _) => ErrorState(
            message: t.historyLoadFailed,
            details: e.toString(),
            retryLabel: t.sourceDetailRetry,
            onRetry: () => ref.invalidate(historyEntriesProvider),
          ),
          data: (entries) {
            if (entries.isEmpty) {
              return EmptyState(
                icon: Icons.history_outlined,
                title: t.historyEmptyTitle,
                message: t.historyEmptySubtitle,
                actionLabel: t.historyEmptyAction,
                onAction: () => context.go('/library'),
              );
            }
            return _HistorySlivers(entries: entries);
          },
        ),
      ),
    );
  }

  /// Clears at once, with Undo — the removed rows are kept until the toast
  /// goes, so asking first would only add a step (the swipe removals here
  /// already work this way).
  Future<void> _clearAll(BuildContext context, WidgetRef ref) async {
    final t = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final restore = ref.read(restoreHistoryEntriesProvider);
    final List<HistoryEntity> removed;
    try {
      removed = await ref.read(clearHistoryProvider)();
    } catch (e) {
      log.w('[history] clear failed: $e');
      messenger.showErrorToast(t.historyClearFailed);
      return;
    }
    if (removed.isEmpty) return;
    messenger.showUndoToast(
      t.historyCleared,
      undoLabel: t.commonUndo,
      onUndo: () => unawaited(
        restore(removed).catchError((Object e) {
          log.w('[history] undo clear failed: $e');
          messenger.showErrorToast(t.historyRestoreFailed);
        }),
      ),
    );
  }
}

// ─── Selection mode ─────────────────────────────────

/// Replaces the app bar while rows are picked.
class _SelectionAppBar extends ConsumerWidget implements PreferredSizeWidget {
  const _SelectionAppBar({required this.selected});

  final Set<int> selected;

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final all = ref.watch(historyEntriesProvider).valueOrNull ?? const [];
    final everything = selected.length == all.length && all.isNotEmpty;

    return AppSelectionTopBar(
      count: selected.length,
      allSelected: everything,
      onExit: () => exitHistorySelection(ref),
      onSelectAll: () => ref.read(historySelectionProvider.notifier).state = {
        for (final r in all) r.history.id,
      },
      onInvert: () => ref.read(historySelectionProvider.notifier).state = {
        for (final r in all)
          if (!selected.contains(r.history.id)) r.history.id,
      },
    );
  }
}

/// The two removals, each in words: just the picked entries, or every
/// entry of their novels. Replaces a scope switch plus one Remove button —
/// two controls for one decision, and the switch took about half of a
/// small phone's height.
class _SelectionActionBar extends ConsumerWidget {
  const _SelectionActionBar({required this.selected});

  final Set<int> selected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    return AppSelectionBar(
      actions: [
        AppSelectionAction(
          icon: Icons.delete_outline,
          label: t.historyRemoveEntries,
          destructive: true,
          onPressed: () =>
              _removeSelected(context, ref, HistoryRemoveScope.chapters),
        ),
        AppSelectionAction(
          icon: Icons.delete_forever_outlined,
          label: t.historyRemoveNovels,
          destructive: true,
          onPressed: () =>
              _removeSelected(context, ref, HistoryRemoveScope.novels),
        ),
      ],
    );
  }

  Future<void> _removeSelected(
    BuildContext context,
    WidgetRef ref,
    HistoryRemoveScope scope,
  ) async {
    final t = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    // EVERYTHING off `ref` is resolved before the await, the notifiers
    // included. This bar is unmounted the moment the selection empties —
    // and the user can empty it themselves, by tapping X or pressing
    // back while the delete is still in flight. A `ref.read` after that
    // point throws (Riverpod asserts the element is not disposed), and
    // because this runs from an unawaited gesture callback the throw
    // would take the toast with it: the delete had already committed,
    // so the user would have cancelled and got an irreversible removal
    // with no Undo. The notifiers stay valid on their own — these
    // providers are not autoDispose.
    final restore = ref.read(restoreHistoryEntriesProvider);
    final rows = ref.read(historyEntriesProvider).valueOrNull ?? const [];
    final selectionNotifier = ref.read(historySelectionProvider.notifier);
    final deleteNovels = ref.read(deleteHistoryNovelsProvider);
    final deleteEntries = ref.read(deleteHistoryEntriesProvider);

    final List<HistoryEntity> removed;
    try {
      if (scope == HistoryRemoveScope.novels) {
        final novelIds = {
          for (final r in rows)
            if (selected.contains(r.history.id)) r.novel.id,
        };
        removed = await deleteNovels(novelIds);
      } else {
        removed = await deleteEntries(selected);
      }
    } catch (e) {
      // Nothing was removed (one transaction): say so and keep the
      // selection, so a second try is one tap away.
      log.w('[history] remove selected failed: $e');
      messenger.showErrorToast(t.historyRemoveFailed);
      return;
    }
    selectionNotifier.state = const {};

    if (removed.isEmpty) return;
    messenger.showUndoToast(
      t.historyRemovedCount(removed.length),
      undoLabel: t.commonUndo,
      // The restore can fail — `history_entries.chapter_id`
      // cascades, so a chapter deleted between the removal and
      // the Undo takes the batch with it. Swallow it as a log
      // rather than an unhandled async error from a tap handler.
      onUndo: () => restore(
        removed,
      ).catchError((Object e) => log.w('[history] undo failed: $e')),
    );
  }
}

// ─── Slivers + grouping ─────────────────────────────────────────────

class _HistorySlivers extends StatelessWidget {
  const _HistorySlivers({required this.entries});

  final List<HistoryRow> entries;

  @override
  Widget build(BuildContext context) {
    // Newest read first, so the days come out newest first.
    final groups = groupByDay(entries, (r) => r.history.readAt);
    final now = DateTime.now();
    return ContentGutter(
      builder: (context, gutter) => CustomScrollView(
        slivers: [
          for (final entry in groups.entries) ...[
            SliverPadding(
              padding: EdgeInsets.symmetric(horizontal: gutter),
              sliver: SliverToBoxAdapter(
                child: DateGroupHeader(
                  label: dayLabel(context, entry.key, now: now),
                ),
              ),
            ),
            SliverPadding(
              padding: EdgeInsets.symmetric(horizontal: gutter),
              sliver: SliverList.builder(
                itemCount: entry.value.length,
                itemBuilder: (ctx, i) => _HistoryRowTile(
                  // Keyed by entry, so a delete rebinds rows to fresh State
                  // instead of handing the next row the previous one's
                  // half-finished swipe.
                  key: ValueKey(entry.value[i].history.id),
                  row: entry.value[i],
                ),
              ),
            ),
          ],
          // Trailing spacer also clears the floating nav (its height is
          // exposed as MediaQuery.padding.bottom by the shell's `extendBody`).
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

class _HistoryRowTile extends ConsumerStatefulWidget {
  const _HistoryRowTile({super.key, required this.row});

  final HistoryRow row;

  @override
  ConsumerState<_HistoryRowTile> createState() => _HistoryRowTileState();
}

class _HistoryRowTileState extends ConsumerState<_HistoryRowTile> {
  /// Release past this and the swipe commits — removing THIS chapter's
  /// entry, so the row falls back to whatever was read before it.
  ///
  /// One tier only. The swipe used to escalate to the novel's whole
  /// history past 70 %: the bigger, rarer action hidden behind the same
  /// invisible gesture. It now lives in the row's menu, in words.
  /// (UI/UX batch 2, decision 3.)
  static const double _kRemoveThreshold = 0.3;

  HistoryRow get row => widget.row;

  /// Enters selection mode (or adds to it) and picks this row.
  void _toggle() {
    final notifier = ref.read(historySelectionProvider.notifier);
    final next = {...notifier.state};
    if (!next.remove(row.history.id)) next.add(row.history.id);
    notifier.state = next;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final t = AppLocalizations.of(context);
    final selection = ref.watch(historySelectionProvider);
    final selecting = selection.isNotEmpty;
    final selected = selection.contains(row.history.id);
    final reveal = (
      color: scheme.errorContainer,
      onColor: scheme.onErrorContainer,
      icon: Icons.delete_outline,
      label: t.historyRemove,
    );
    return Dismissible(
      key: ValueKey('history-${row.history.id}'),
      // Swiping is off while selecting: a drag would fight the mode, and
      // the contextual bar already offers both scopes for the whole
      // selection.
      direction: selecting
          ? DismissDirection.none
          : DismissDirection.horizontal,
      // Keyed on BOTH resolved directions rather than on `horizontal`:
      // Dismissible looks the threshold up by
      // `_extentToDirection(_dragExtent)`, which on the X axis only ever
      // returns startToEnd or endToStart. A `horizontal` key never
      // matches, so it silently fell back to Flutter's 0.4 default and
      // the tuned value here did nothing at all.
      dismissThresholds: const {
        DismissDirection.startToEnd: _kRemoveThreshold,
        DismissDirection.endToStart: _kRemoveThreshold,
      },
      background: SwipeReveal(
        alignment: AlignmentDirectional.centerStart,
        color: reveal.color,
        onColor: reveal.onColor,
        icon: reveal.icon,
        label: reveal.label,
        iconLeading: true,
      ),
      secondaryBackground: SwipeReveal(
        alignment: AlignmentDirectional.centerEnd,
        color: reveal.color,
        onColor: reveal.onColor,
        icon: reveal.icon,
        label: reveal.label,
        iconLeading: false,
      ),
      onDismissed: (_) => _remove(context, ref, t),
      // The swipe is a shortcut, never the only way: it is invisible
      // until tried and path-based (WCAG 2.5.1 wants a single-pointer
      // alternative). Screen readers get both scopes as actions on the
      // row; everyone else gets the menu.
      child: Semantics(
        customSemanticsActions: selecting
            ? null
            : {
                CustomSemanticsAction(label: t.historyRemoveThisChapter): () =>
                    _remove(context, ref, t),
                CustomSemanticsAction(label: t.historyRemoveThisNovel): () =>
                    _removeNovel(context, ref, t),
              },
        child: ListTile(
          selected: selected,
          selectedTileColor: AppTints.selected(scheme),
          // The tick sits ON the cover rather than in a new leading
          // column, so entering selection does not shift every row
          // sideways under the finger that just long-pressed one.
          leading: SizedBox(
            width: 44,
            child: AspectRatio(
              aspectRatio: 3 / 4,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.card / 2),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    NovelCover(
                      coverUrl: row.novel.coverUrl,
                      title: row.novel.title,
                      novelId: row.novel.id,
                      memCacheWidth: 120,
                    ),
                    if (selected)
                      ColoredBox(
                        color: scheme.primary.withValues(alpha: 0.65),
                        child: Icon(
                          Icons.check,
                          size: 22,
                          color: scheme.onPrimary,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          title: Text(
            row.novel.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodyLarge,
          ),
          // Chapter AND time on one metadata line. The timestamp used to
          // sit in the trailing slot, where it competed with the two
          // buttons for the same ~130dp and left long Arabic titles
          // truncated mid-word. It is metadata about the entry, so it
          // belongs with the chapter it describes; the title gets the
          // width back.
          subtitle: Row(
            children: [
              // Flexible, not Expanded: a short chapter name should let
              // the time sit right beside it rather than be pushed to
              // the far edge.
              Flexible(
                child: Text(
                  row.chapter.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
              Text(
                // The day is in the group's line; the row says when.
                '  ·  ${clockTime(context, row.history.readAt)}',
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
              ),
            ],
          ),
          // One menu instead of two look-alike bins: the words say which
          // removal you get, the row gets a slot back for its title, and
          // the target is a full 48 dp. It steps aside in selection mode,
          // where the scope is chosen once for everything picked.
          trailing: selecting
              ? null
              : PopupMenuButton<_HistoryRowAction>(
                  icon: Icon(Icons.more_vert, color: scheme.onSurfaceVariant),
                  tooltip: t.historyRowActions,
                  onSelected: (action) => switch (action) {
                    _HistoryRowAction.entry => _remove(context, ref, t),
                    _HistoryRowAction.novel => _removeNovel(context, ref, t),
                  },
                  itemBuilder: (_) => [
                    PopupMenuItem(
                      value: _HistoryRowAction.entry,
                      child: MenuItemRow(
                        icon: Icons.remove_circle_outline,
                        label: t.historyRemoveThisChapter,
                      ),
                    ),
                    PopupMenuItem(
                      value: _HistoryRowAction.novel,
                      child: MenuItemRow(
                        icon: Icons.delete_outline,
                        label: t.historyRemoveThisNovel,
                      ),
                    ),
                  ],
                ),
          onTap: selecting
              ? _toggle
              : () => context.push('/reader/${row.chapter.id}'),
          // Long-press to enter selection — the same gesture Library
          // uses, so it is a habit the user already has.
          onLongPress: () {
            HapticFeedback.selectionClick();
            _toggle();
          },
        ),
      ),
    );
  }

  /// Menu: every entry this novel has, not just the one on screen. Undo
  /// restores all of them.
  void _removeNovel(BuildContext context, WidgetRef ref, AppLocalizations t) {
    final messenger = ScaffoldMessenger.of(context);
    // Resolved now, for the same reason as in `_remove` below: this tile
    // is unmounted the moment the feed re-emits, and the toast
    // outlives it.
    final restore = ref.read(restoreHistoryEntriesProvider);
    // Started now, awaited only if Undo is tapped — and a Future nobody
    // observes turns a DB failure into an unhandled async error. Absorb
    // it into "nothing was removed", which is also exactly what Undo
    // should then put back.
    final removed = ref
        .read(deleteNovelHistoryProvider)(row.novel.id)
        .catchError((Object e) {
          log.w('[history] remove novel failed: $e');
          messenger.showErrorToast(t.historyRemoveFailed);
          return <HistoryEntity>[];
        });
    messenger.showUndoToast(
      t.historyRemovedAll,
      undoLabel: t.commonUndo,
      // The delete is still in flight when the toast appears, so
      // Undo waits for the rows it has to put back rather than
      // racing the transaction that produced them.
      onUndo: () async {
        try {
          await restore(await removed);
        } catch (e) {
          log.w('[history] undo remove novel failed: $e');
          messenger.showErrorToast(t.historyRestoreFailed);
        }
      },
    );
  }

  void _remove(BuildContext context, WidgetRef ref, AppLocalizations t) {
    final messenger = ScaffoldMessenger.of(context);
    final entry = row.history;
    // Resolve the restore callback NOW, while this row is still mounted.
    // Deleting makes the joined stream re-emit without this row, so the tile
    // is unmounted in the same frame — but the toast is owned by the
    // app-level ScaffoldMessenger and outlives it. Reading `ref` from inside
    // `onPressed` would then hit Riverpod's disposed-consumer `StateError`
    // (a real throw, not an assert — it fires in release too), which a
    // gesture callback swallows into the error log, leaving Undo silently
    // inert. Same hazard documented in `plugin_error_toast.dart`.
    final restore = ref.read(restoreHistoryEntryProvider);
    // Fire-and-forget delete: the joined stream re-emits without this row
    // and the list rebuilds — no manual removal. Nothing else rebuilds this
    // list between the dismiss and that re-emit, so the dismissed row is
    // never rebuilt (avoids the "dismissed widget still in the tree" assert).
    // Whether it really went: Undo puts back only what was removed (a
    // failed delete shows its own error, and its Undo does nothing).
    final removed = ref
        .read(deleteHistoryEntryProvider)(entry.id)
        .then((_) => true)
        .catchError((Object e) {
          log.w('[history] remove failed: $e');
          messenger.showErrorToast(t.historyRemoveFailed);
          return false;
        });
    messenger.showUndoToast(
      t.historyRemoved,
      undoLabel: t.commonUndo,
      onUndo: () async {
        try {
          if (!await removed) return;
          await restore(entry);
        } catch (e) {
          log.w('[history] undo remove failed: $e');
          messenger.showErrorToast(t.historyRestoreFailed);
        }
      },
    );
  }
}

enum _HistoryRowAction { entry, novel }
