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

    return Scaffold(
      appBar: AppBar(
        title: Text(t.tabUpdates),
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
              itemBuilder: (ctx, i) => _UpdatesRowTile(row: rows[i]),
            ),
          );
        },
      ),
    );
  }
}

class _UpdatesRowTile extends StatelessWidget {
  const _UpdatesRowTile({required this.row});

  final UpdatesRow row;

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
