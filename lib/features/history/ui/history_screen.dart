// History tab — Phase 4.5.
//
// Watches `historyEntriesProvider` (Drift stream of `history_entries`
// joined with `chapters` + `novels`, ordered by `readAt` desc). Renders
// entries grouped by date bucket — Today / Yesterday / Earlier this
// week / Earlier — with a small cover thumb + novel title + chapter
// name + relative time. Tap → push `/reader/:chapterId`.
//
// AppBar action: "Clear history" with adaptive destructive confirm.
// Wipes `history_entries` rows only — does NOT touch
// `chapters.isRead` / `lastReadAt`, so the user's reading state is
// preserved even after clearing the feed.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/spacing.dart';
import '../../../core/theme/theme_tokens.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../widgets/adaptive/adaptive.dart';
import '../../../widgets/error_state.dart';
import '../../../widgets/novel_cover.dart';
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
          message: t.libraryLoadFailed,
          details: e.toString(),
          retryLabel: t.sourceDetailRetry,
          onRetry: () => ref.invalidate(historyEntriesProvider),
        ),
        data: (entries) {
          if (entries.isEmpty) return const _HistoryEmptyState();
          return _HistoryList(entries: entries);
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

// ─── List + grouping ────────────────────────────────────────────────

class _HistoryList extends StatelessWidget {
  const _HistoryList({required this.entries});

  final List<HistoryRow> entries;

  @override
  Widget build(BuildContext context) {
    final groups = _groupByBucket(entries);
    // Flatten groups into a single ListView with sticky-ish headers.
    // (Not StickyHeaderList yet — adequate for v1; can add a sticky
    // implementation in a polish iteration.)
    final items = <_HistoryItem>[];
    for (final entry in groups.entries) {
      items.add(_HeaderItem(bucket: entry.key));
      for (final row in entry.value) {
        items.add(_RowItem(row: row));
      }
    }

    return ListView.builder(
      padding: const EdgeInsets.only(bottom: AppSpacing.lg),
      itemCount: items.length,
      itemBuilder: (ctx, i) {
        final item = items[i];
        if (item is _HeaderItem) {
          return _HistorySectionHeader(bucket: item.bucket);
        }
        return _HistoryRowTile(row: (item as _RowItem).row);
      },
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

/// Sealed-ish item kinds for the flat list. Keeps the builder linear
/// without an external sticky-header dep.
sealed class _HistoryItem {
  const _HistoryItem();
}

class _HeaderItem extends _HistoryItem {
  const _HeaderItem({required this.bucket});
  final _Bucket bucket;
}

class _RowItem extends _HistoryItem {
  const _RowItem({required this.row});
  final HistoryRow row;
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
      color: scheme.surfaceContainerHighest,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.sm,
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelMedium?.copyWith(
          color: scheme.onSurfaceVariant,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}

class _HistoryRowTile extends StatelessWidget {
  const _HistoryRowTile({required this.row});

  final HistoryRow row;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ListTile(
      leading: SizedBox(
        width: 44,
        child: AspectRatio(
          aspectRatio: 3 / 4,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.card / 2),
            child: NovelCover(
              coverUrl: row.novel.coverUrl,
              title: row.novel.title,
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
        ).textTheme.bodySmall?.copyWith(color: scheme.outline),
      ),
      onTap: () => context.push('/reader/${row.chapter.id}'),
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
            Icon(Icons.history_outlined, size: 64, color: scheme.outline),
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
