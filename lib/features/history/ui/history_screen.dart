// History tab — Phase 4.5.
//
// Watches `historyEntriesProvider` (Drift stream of `history_entries`
// joined with `chapters` + `novels`, ordered by `readAt` desc). Renders
// entries grouped by date bucket — Today / Yesterday / Earlier this
// week / Earlier — with a small cover thumb + novel title + chapter
// name + relative time. Tap → push `/reader/:chapterId`.
//
// Layout uses a `CustomScrollView` so each bucket gets its own
// `SliverPersistentHeader(pinned: true)` — the header stays glued to
// the top of the viewport as rows in its bucket scroll past, then is
// pushed up by the next bucket's header (iOS/Telegram convention).
//
// Swipe on a row has two tiers, decided by how far it travels: past
// ~30 % removes that CHAPTER's entry, so the row falls back to whatever
// was read before it; past ~70 % removes the NOVEL's history entirely.
// Both are undoable from the snackbar.
//
// AppBar action: "Clear history" with adaptive destructive confirm.
// Every removal here — swipe or Clear — wipes `history_entries` rows
// only, and does NOT touch `chapters.isRead` / `lastReadAt`, so the
// user's reading state survives clearing the feed.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/database/database.dart' show HistoryEntity;
import '../../../core/theme/spacing.dart';
import '../../../core/theme/theme_tokens.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../widgets/adaptive/adaptive.dart';
import '../../../widgets/error_state.dart';
import '../../../widgets/novel_cover.dart';
import '../../../widgets/swipe_reveal.dart';
import '../data/history_providers.dart';

class HistoryScreen extends ConsumerWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final asyncEntries = ref.watch(historyEntriesProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(t.tabHistory),
        actions: [
          asyncEntries.maybeWhen(
            data: (entries) => entries.isEmpty
                ? const SizedBox.shrink()
                : IconButton(
                    icon: const Icon(Icons.delete_sweep_outlined),
                    tooltip: t.historyClearAll,
                    onPressed: () => _confirmClear(context, ref),
                  ),
            orElse: () => const SizedBox.shrink(),
          ),
        ],
      ),
      body: asyncEntries.when(
        loading: () => const Center(child: AdaptiveProgressIndicator()),
        error: (e, _) => ErrorState(
          message: t.historyLoadFailed,
          details: e.toString(),
          retryLabel: t.sourceDetailRetry,
          onRetry: () => ref.invalidate(historyEntriesProvider),
        ),
        data: (entries) {
          if (entries.isEmpty) return const _HistoryEmptyState();
          return _HistorySlivers(entries: entries);
        },
      ),
    );
  }

  Future<void> _confirmClear(BuildContext context, WidgetRef ref) async {
    final t = AppLocalizations.of(context);
    final confirmed = await showAdaptiveDestructiveDialog(
      context: context,
      title: t.historyClearConfirmTitle,
      message: t.historyClearConfirmBody,
      destructiveLabel: t.historyClearAll,
    );
    if (confirmed != true) return;
    await ref.read(clearHistoryProvider)();
  }
}

// ─── Slivers + grouping ─────────────────────────────────────────────

class _HistorySlivers extends StatelessWidget {
  const _HistorySlivers({required this.entries});

  final List<HistoryRow> entries;

  @override
  Widget build(BuildContext context) {
    final groups = _groupByBucket(entries);
    return CustomScrollView(
      slivers: [
        for (final entry in groups.entries) ...[
          SliverPersistentHeader(
            pinned: true,
            delegate: _BucketHeaderDelegate(bucket: entry.key),
          ),
          SliverList.builder(
            itemCount: entry.value.length,
            itemBuilder: (ctx, i) => _HistoryRowTile(
              // Keyed by entry, so a delete rebinds rows to fresh State
              // instead of handing the next row the previous one's
              // half-finished swipe. See `_escalated`.
              key: ValueKey(entry.value[i].history.id),
              row: entry.value[i],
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
    );
  }

  /// Bucket key by relative date. Insertion order is Today → Yesterday
  /// → ThisWeek → Earlier — matches the desc-by-readAt sort of the
  /// underlying query.
  Map<_Bucket, List<HistoryRow>> _groupByBucket(List<HistoryRow> rows) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));
    final weekAgo = today.subtract(const Duration(days: 7));

    final groups = <_Bucket, List<HistoryRow>>{};
    for (final row in rows) {
      final readAt = row.history.readAt;
      final readDate = DateTime(readAt.year, readAt.month, readAt.day);
      final bucket = !readDate.isBefore(today)
          ? _Bucket.today
          : !readDate.isBefore(yesterday)
          ? _Bucket.yesterday
          : !readDate.isBefore(weekAgo)
          ? _Bucket.thisWeek
          : _Bucket.earlier;
      groups.putIfAbsent(bucket, () => []).add(row);
    }
    return groups;
  }
}

enum _Bucket { today, yesterday, thisWeek, earlier }

/// Pinned sliver header that displays the bucket label. Fixed extent
/// keeps layout cheap — no measure pass per scroll tick.
class _BucketHeaderDelegate extends SliverPersistentHeaderDelegate {
  _BucketHeaderDelegate({required this.bucket});

  final _Bucket bucket;

  static const double _extent = 36;

  @override
  double get minExtent => _extent;

  @override
  double get maxExtent => _extent;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return _HistorySectionHeader(bucket: bucket);
  }

  @override
  bool shouldRebuild(covariant _BucketHeaderDelegate oldDelegate) {
    return oldDelegate.bucket != bucket;
  }
}

class _HistorySectionHeader extends StatelessWidget {
  const _HistorySectionHeader({required this.bucket});

  final _Bucket bucket;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final label = switch (bucket) {
      _Bucket.today => t.historyGroupToday,
      _Bucket.yesterday => t.historyGroupYesterday,
      _Bucket.thisWeek => t.historyGroupThisWeek,
      _Bucket.earlier => t.historyGroupEarlier,
    };
    return Container(
      width: double.infinity,
      // Opaque surface — rows scrolling underneath the pinned header
      // need to be masked, not show through.
      color: scheme.surfaceContainerHighest,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.sm,
      ),
      alignment: AlignmentDirectional.centerStart,
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelMedium?.copyWith(
          color: scheme.onSurfaceVariant,
          letterSpacing: 0.5,
          fontWeight: FontWeight.w600,
        ),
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
  static const double _kRemoveThreshold = 0.3;

  /// Carry on to here and the same gesture escalates to removing the
  /// novel's whole history. Far enough that it cannot be reached by
  /// accident on the way to the first tier, close enough to be a
  /// continuation of one motion rather than a separate gesture.
  static const double _kRemoveAllThreshold = 0.7;

  /// Whether the swipe is currently in the escalated tier. Kept in state
  /// only to repaint the reveal — the drag itself is Dismissible's.
  bool _escalated = false;

  /// True once the finger has lifted, which freezes [_escalated].
  ///
  /// Load-bearing, and the reason this is driven off a raw `Listener`
  /// rather than `confirmDismiss`: `onUpdate` keeps firing after release
  /// while the row animates out, running `progress` up to 1.0, and
  /// Dismissible only calls `confirmDismiss` once that animation has
  /// COMPLETED. Freezing there would be too late — every committed
  /// swipe would read as the escalated tier, so a gentle swipe would
  /// wipe the novel's whole history. Measured: a 45 %-width drag
  /// reported 0.0, 0.425, 0.425, 0.925, 1.0.
  bool _released = false;

  HistoryRow get row => widget.row;

  @override
  void didUpdateWidget(covariant _HistoryRowTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Belt to the key's braces. If this State is ever handed a different
    // entry, an unfinished swipe's tier must not carry over to it — the
    // failure mode is removing a novel's whole history when the user
    // asked for one chapter.
    if (oldWidget.row.history.id != widget.row.history.id) {
      _released = false;
      _escalated = false;
    }
  }

  void _onUpdate(DismissUpdateDetails details) {
    // A fresh drag always starts at 0 (measured), which is the one signal
    // available when the finger lands on the revealed strip of a row that
    // is still springing back — there `onPointerDown` never fires,
    // because the Listener rides inside the translated child.
    if (details.progress == 0) {
      _released = false;
      if (_escalated) setState(() => _escalated = false);
      return;
    }
    if (_released) return;
    final escalated = details.progress >= _kRemoveAllThreshold;
    if (escalated == _escalated) return;
    // The reveal changing colour and wording is the only signal that the
    // gesture now means something bigger, and the user is looking at
    // their thumb rather than at the row — so confirm it by touch too.
    HapticFeedback.selectionClick();
    setState(() => _escalated = escalated);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final t = AppLocalizations.of(context);
    // Swipe either direction to remove this chapter's entry; keep going
    // to remove the novel's entire history. Both are undoable from the
    // snackbar, and neither touches reading state — only the feed.
    final reveal = (
      color: _escalated ? scheme.error : scheme.errorContainer,
      onColor: _escalated ? scheme.onError : scheme.onErrorContainer,
      icon: _escalated ? Icons.delete_forever_outlined : Icons.delete_outline,
      label: _escalated ? t.historyRemoveAll : t.historyRemove,
    );
    return Dismissible(
      key: ValueKey('history-${row.history.id}'),
      direction: DismissDirection.horizontal,
      // Commit at the FIRST tier; the second is read off how far the
      // swipe actually got, via `onUpdate`.
      //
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
      onUpdate: _onUpdate,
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
      onDismissed: (_) =>
          _escalated ? _removeNovel(context, ref, t) : _remove(context, ref, t),
      // Raw pointer events, so the tier is decided by where the FINGER
      // ended rather than where the exit animation got to. See
      // [_released]. A Listener observes without competing in the
      // gesture arena, so the drag and the row's own tap still work.
      child: Listener(
        onPointerDown: (_) {
          _released = false;
          if (_escalated) setState(() => _escalated = false);
        },
        onPointerUp: (_) => _released = true,
        onPointerCancel: (_) => _released = true,
        child: ListTile(
          leading: SizedBox(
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
          ),
          title: Text(
            row.novel.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodyLarge,
          ),
          subtitle: Text(
            row.chapter.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
          ),
          trailing: Text(
            _formatRelative(context, row.history.readAt),
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
          ),
          onTap: () => context.push('/reader/${row.chapter.id}'),
        ),
      ),
    );
  }

  /// Full-swipe tier: every entry this novel has, not just the one on
  /// screen. Undo restores all of them.
  void _removeNovel(BuildContext context, WidgetRef ref, AppLocalizations t) {
    final messenger = ScaffoldMessenger.of(context);
    // Resolved now, for the same reason as in `_remove` below: this tile
    // is unmounted the moment the feed re-emits, and the SnackBar
    // outlives it.
    final restore = ref.read(restoreHistoryEntriesProvider);
    // Started now, awaited only if Undo is tapped — and a Future nobody
    // observes turns a DB failure into an unhandled async error. Absorb
    // it into "nothing was removed", which is also exactly what Undo
    // should then put back.
    final removed = ref
        .read(deleteNovelHistoryProvider)(row.novel.id)
        .catchError((Object _) => <HistoryEntity>[]);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(t.historyRemovedAll),
          action: SnackBarAction(
            label: t.commonUndo,
            // The delete is still in flight when the SnackBar appears, so
            // Undo waits for the rows it has to put back rather than
            // racing the transaction that produced them.
            onPressed: () async => restore(await removed),
          ),
        ),
      );
  }

  void _remove(BuildContext context, WidgetRef ref, AppLocalizations t) {
    final messenger = ScaffoldMessenger.of(context);
    final entry = row.history;
    // Resolve the restore callback NOW, while this row is still mounted.
    // Deleting makes the joined stream re-emit without this row, so the tile
    // is unmounted in the same frame — but the SnackBar is owned by the
    // app-level ScaffoldMessenger and outlives it. Reading `ref` from inside
    // `onPressed` would then hit Riverpod's disposed-consumer `StateError`
    // (a real throw, not an assert — it fires in release too), which a
    // gesture callback swallows into the error log, leaving Undo silently
    // inert. Same hazard documented in `plugin_error_banner.dart`.
    final restore = ref.read(restoreHistoryEntryProvider);
    // Fire-and-forget delete: the joined stream re-emits without this row
    // and the list rebuilds — no manual removal. Nothing else rebuilds this
    // list between the dismiss and that re-emit, so the dismissed row is
    // never rebuilt (avoids the "dismissed widget still in the tree" assert).
    ref.read(deleteHistoryEntryProvider)(entry.id).catchError((Object _) {});
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(t.historyRemoved),
          action: SnackBarAction(
            label: t.commonUndo,
            onPressed: () => restore(entry),
          ),
        ),
      );
  }

  /// "5m", "3h", "2d", or a localised short date for older entries.
  static String _formatRelative(BuildContext context, DateTime when) {
    final now = DateTime.now();
    final diff = now.difference(when);
    if (diff.inMinutes < 1) return '<1m';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m';
    if (diff.inHours < 24) return '${diff.inHours}h';
    if (diff.inDays < 7) return '${diff.inDays}d';
    final locale = Localizations.localeOf(context).toString();
    try {
      return DateFormat.MMMd(locale).format(when);
    } catch (_) {
      return DateFormat.MMMd().format(when);
    }
  }
}

class _HistoryEmptyState extends StatelessWidget {
  const _HistoryEmptyState();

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
              Icons.history_outlined,
              size: 64,
              color: scheme.onSurfaceVariant.withValues(alpha: 0.5),
            ),
            const SizedBox(height: AppSpacing.lg),
            Text(
              t.historyEmptyTitle,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              t.historyEmptySubtitle,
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
