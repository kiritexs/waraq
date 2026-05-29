// Updates tab — Phase 4.6 MVP.
//
// Lists unread chapters from library novels, ordered by `date_upload`
// desc. Pull-to-refresh kicks off a library-wide
// `PluginService.getNovelDetails` sweep via `LibraryRefreshService`;
// new chapters from any source appear in the feed automatically (the
// Drift stream picks up the upserts).
//
// Polish deferred:
//   - Background refresh scheduler (WorkManager / iOS background tasks
//     in Phase 6 / 7)
//   - Delta-based "since last check" semantics with `lastUpdateCheck`
//     watermark + per-novel "X new chapters" badges
//   - Mark-all-read / per-row bookmark / download actions
//   - Filter by source

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/settings/app_settings_service.dart';
import '../../../core/theme/spacing.dart';
import '../../../core/theme/theme_tokens.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../widgets/adaptive/adaptive.dart';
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
        messenger?.showSnackBar(
          SnackBar(content: Text(t.updatesRefreshFailed)),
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
    final previousRefreshed = ref
        .watch(previousRefreshedAtProvider)
        .valueOrNull;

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
          return RefreshIndicator(
            onRefresh: _refreshAll,
            child: ListView.builder(
              padding: const EdgeInsets.only(bottom: AppSpacing.lg),
              itemCount: rows.length,
              itemBuilder: (ctx, i) => _UpdatesRowTile(
                row: rows[i],
                isNew: isChapterNew(rows[i], previousRefreshed),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// A chapter is "NEW" when:
///   - it has a `dateUpload` value (so we have something to compare),
///   - AND a previous refresh has been recorded (so we have a baseline),
///   - AND `dateUpload` is strictly after that baseline (the chapter
///     appeared on the source after the user's prior sync).
///
/// Top-level + pure so we can unit-test the rule independently of the
/// widget tree.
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

/// Relative-time formatter shared between the AppBar subtitle and the
/// "NEW" pill computation. Localised "just now" via [AppLocalizations]
/// (`updatesRefreshedJustNow`); units stay numeric so they collapse
/// nicely across locales.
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

class _UpdatesRowTile extends StatelessWidget {
  const _UpdatesRowTile({required this.row, required this.isNew});

  final UpdatesRow row;
  final bool isNew;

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
      title: Row(
        children: [
          if (isNew) ...[
            const _NewPill(),
            const SizedBox(width: AppSpacing.sm),
          ],
          Expanded(
            child: Text(
              row.novel.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodyLarge,
            ),
          ),
        ],
      ),
      subtitle: Text(
        row.chapter.name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: Theme.of(
          context,
        ).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
      ),
      trailing: row.chapter.dateUpload != null
          ? Text(
              _formatDate(context, row.chapter.dateUpload!),
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: scheme.outline),
            )
          : null,
      onTap: () => context.push('/reader/${row.chapter.id}'),
    );
  }

  static String _formatDate(BuildContext context, DateTime date) {
    final locale = Localizations.localeOf(context).toString();
    try {
      return DateFormat.MMMd(locale).format(date);
    } catch (_) {
      return DateFormat.MMMd().format(date);
    }
  }
}

class _NewPill extends StatelessWidget {
  const _NewPill();

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: scheme.primary,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        t.updatesNewBadge,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: scheme.onPrimary,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}

class _UpdatesEmptyState extends StatelessWidget {
  const _UpdatesEmptyState({required this.onRefresh});

  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    // Wrap the empty state in a refreshable scrollable so pull-to-
    // refresh works even when there's nothing to scroll.
    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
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
                      color: scheme.outline,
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
