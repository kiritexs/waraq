// Updates tab — delta feed of newly-fetched chapters.
//
// Shows UNREAD chapters of library novels that were first fetched
// (`chapters.dateFetch`) AFTER the novel was added to the library
// (`novels.dateAddedToLibrary`) — i.e. genuinely-new chapters, not the
// backlog that already existed when you added the novel. See
// `updatesProvider`.
//
// Laid out like the History tab: a `CustomScrollView` with one pinned
// `SliverPersistentHeader` per date bucket (Today / Yesterday / Earlier
// this week / Earlier) grouped by when the chapter was fetched, so the
// bucket label stays glued to the top as its rows scroll past.
//
// Pull-to-refresh / the AppBar refresh button kick off a library-wide
// `LibraryRefreshService` sweep; new chapters land in the feed via the
// Drift stream.

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/settings/app_settings_service.dart';
import '../../../core/theme/spacing.dart';
import '../../../core/theme/theme_tokens.dart';
import '../../../core/utils/error_messages.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../widgets/adaptive/adaptive.dart';
import '../../../widgets/app_snack_bar.dart';
import '../../../widgets/error_state.dart';
import '../../../widgets/novel_cover.dart';
import '../data/updates_providers.dart';

class UpdatesScreen extends ConsumerStatefulWidget {
  const UpdatesScreen({super.key});

  @override
  ConsumerState<UpdatesScreen> createState() => _UpdatesScreenState();
}

class _UpdatesScreenState extends ConsumerState<UpdatesScreen> {
  bool _refreshing = false;

  Future<void> _refreshAll() async {
    if (_refreshing) return;
    setState(() => _refreshing = true);
    final t = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.maybeOf(context);
    try {
      final service = await ref.read(libraryRefreshServiceProvider.future);
      final result = await service.refreshAll();
      if (!mounted) return;
      if (result.hasFailures) {
        // When EVERY per-novel failure looks like a connection error,
        // surface the localized "no internet" line — that's clearly the
        // single root cause and is more actionable than "some sources
        // didn't respond." Mixed/non-network failures keep the original
        // copy so a single flaky source still reads correctly.
        final allConnection =
            result.errors.values.isNotEmpty &&
            result.errors.values.every(isConnectionError);
        messenger?.showErrorSnackBar(
          SnackBar(
            content: Text(
              allConnection ? t.errorNoConnection : t.updatesRefreshFailed,
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _refreshing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final asyncRows = ref.watch(updatesProvider);
    final lastRefreshed = ref.watch(lastRefreshedAtProvider).valueOrNull;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: NavigationToolbar.kMiddleSpacing,
        title: _UpdatesAppBarTitle(lastRefreshed: lastRefreshed),
        actions: [
          IconButton(
            icon: _refreshing
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: AdaptiveProgressIndicator(),
                  )
                : const Icon(Icons.refresh),
            tooltip: t.updatesRefreshing,
            onPressed: _refreshing ? null : _refreshAll,
          ),
        ],
      ),
      body: asyncRows.when(
        loading: () => const Center(child: AdaptiveProgressIndicator()),
        error: (e, _) => ErrorState(
          message: t.updatesLoadFailed,
          details: e.toString(),
          retryLabel: t.sourceDetailRetry,
          onRetry: () => ref.invalidate(updatesProvider),
        ),
        data: (rows) {
          if (rows.isEmpty) {
            return _UpdatesEmptyState(onRefresh: _refreshAll);
          }
          return RefreshIndicator.adaptive(
            onRefresh: _refreshAll,
            child: _UpdatesSlivers(rows: rows),
          );
        },
      ),
    );
  }
}

// ─── Slivers + date grouping (mirrors the History tab) ──────────────

class _UpdatesSlivers extends StatelessWidget {
  const _UpdatesSlivers({required this.rows});

  final List<UpdatesRow> rows;

  @override
  Widget build(BuildContext context) {
    final groups = _groupByBucket(rows);
    return CustomScrollView(
      slivers: [
        for (final entry in groups.entries) ...[
          SliverPersistentHeader(
            pinned: true,
            delegate: _BucketHeaderDelegate(bucket: entry.key),
          ),
          SliverList.builder(
            itemCount: entry.value.length,
            itemBuilder: (ctx, i) => _UpdatesRowTile(row: entry.value[i]),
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

  /// Buckets rows by `chapter.dateFetch` (when the chapter first appeared
  /// in the feed). Insertion order Today → Yesterday → ThisWeek → Earlier
  /// matches the desc-by-dateFetch sort of the underlying query.
  Map<_Bucket, List<UpdatesRow>> _groupByBucket(List<UpdatesRow> rows) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    // Calendar days, not 24-hour steps — see the same buckets in
    // history_screen.dart: on a day the clock changes, `today - 24h` is
    // not yesterday's midnight.
    final yesterday = DateTime(now.year, now.month, now.day - 1);
    final weekAgo = DateTime(now.year, now.month, now.day - 7);

    final groups = <_Bucket, List<UpdatesRow>>{};
    for (final row in rows) {
      // `dateFetch` is guaranteed non-null by the query filter; fall back
      // defensively just in case.
      final when = row.chapter.dateFetch ?? now;
      final date = DateTime(when.year, when.month, when.day);
      final bucket = !date.isBefore(today)
          ? _Bucket.today
          : !date.isBefore(yesterday)
          ? _Bucket.yesterday
          : !date.isBefore(weekAgo)
          ? _Bucket.thisWeek
          : _Bucket.earlier;
      groups.putIfAbsent(bucket, () => []).add(row);
    }
    return groups;
  }
}

enum _Bucket { today, yesterday, thisWeek, earlier }

/// Pinned sliver header with the bucket label. Fixed extent keeps layout
/// cheap. Reuses the History group labels (identical text).
class _BucketHeaderDelegate extends SliverPersistentHeaderDelegate {
  _BucketHeaderDelegate({required this.bucket});

  final _Bucket bucket;
  static const double _extent = 36;

  @override
  double get minExtent => _extent;
  @override
  double get maxExtent => _extent;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlaps) {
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

  @override
  bool shouldRebuild(covariant _BucketHeaderDelegate oldDelegate) =>
      oldDelegate.bucket != bucket;
}

class _UpdatesRowTile extends StatelessWidget {
  const _UpdatesRowTile({required this.row});

  final UpdatesRow row;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final when = row.chapter.dateFetch;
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
      trailing: when == null
          ? null
          : Text(
              _formatAgo(context, when),
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
            ),
      onTap: () => context.push('/reader/${row.chapter.id}'),
    );
  }
}

/// A chapter is "NEW" when it has a `dateUpload`, a previous refresh was
/// recorded, and `dateUpload` is strictly after that baseline. Retained
/// (and unit-tested) as a pure helper; the delta feed now shows only
/// post-add chapters so a per-row pill is no longer rendered.
bool isChapterNew(UpdatesRow row, DateTime? previousRefreshedAt) {
  final upload = row.chapter.dateUpload;
  if (upload == null || previousRefreshedAt == null) return false;
  return upload.isAfter(previousRefreshedAt);
}

class _UpdatesAppBarTitle extends StatelessWidget {
  const _UpdatesAppBarTitle({required this.lastRefreshed});

  final DateTime? lastRefreshed;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final subtitle = lastRefreshed == null
        ? t.updatesRefreshedNever
        : t.updatesRefreshedAgo(_formatAgo(context, lastRefreshed!));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(t.tabUpdates),
        const SizedBox(height: 2),
        Text(
          subtitle,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: scheme.onSurfaceVariant,
            fontWeight: FontWeight.w400,
          ),
        ),
      ],
    );
  }
}

/// Relative-time formatter shared by the AppBar subtitle and the row
/// trailing. Localised "just now"; units stay numeric.
String _formatAgo(BuildContext context, DateTime when) {
  final t = AppLocalizations.of(context);
  final diff = DateTime.now().difference(when);
  if (diff.inSeconds < 60) return t.updatesRefreshedJustNow;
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

class _UpdatesEmptyState extends StatelessWidget {
  const _UpdatesEmptyState({required this.onRefresh});

  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    return RefreshIndicator.adaptive(
      onRefresh: onRefresh,
      child: ListView(
        // Keep pull-to-refresh reachable on a short list WITHOUT discarding
        // the platform physics — a bare AlwaysScrollableScrollPhysics()
        // replaced iOS's BouncingScrollPhysics, so this one list scrolled
        // with Android clamping on iPhone while every other list bounced.
        physics: const AlwaysScrollableScrollPhysics().applyTo(
          ScrollConfiguration.of(context).getScrollPhysics(context),
        ),
        children: [
          SizedBox(
            height: MediaQuery.sizeOf(context).height * 0.6,
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.xl),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.new_releases_outlined,
                      size: 64,
                      color: scheme.onSurfaceVariant.withValues(alpha: 0.5),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    Text(
                      t.updatesEmptyTitle,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      t.updatesEmptySubtitle,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
