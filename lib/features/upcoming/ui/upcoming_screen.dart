// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Upcoming — when each library novel is expected to release next.
//
// A date-bucketed list (Expected already / Today / Tomorrow / This week
// / Later) rather than Mihon's month calendar. A calendar answers "what
// happens on the 14th"; the question people actually have is "what is
// coming soon", and a bucketed list answers that in one screen without
// horizontal paging — the same shape History already uses, so the app
// stays internally consistent.
//
// Every date here is an ESTIMATE derived from the novel's own release
// history, which is why the footer says so. Presenting a guess as a
// schedule without saying it's a guess is how a nice feature turns into
// "the app lied to me".

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/database/database.dart';
import '../../../core/theme/spacing.dart';
import '../../../core/theme/theme_tokens.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../widgets/app_panel.dart';
import '../../../widgets/content_width.dart';
import '../../../widgets/error_state.dart';
import '../../../widgets/novel_cover.dart';
import '../data/upcoming_providers.dart';

class UpcomingScreen extends ConsumerWidget {
  const UpcomingScreen({super.key, this.now});

  /// Injectable clock so the bucketing is testable without waiting for
  /// midnight. Null → the real clock.
  final DateTime? now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final async = ref.watch(upcomingNovelsProvider);

    return Scaffold(
      appBar: AppBar(title: Text(t.upcomingTitle)),
      body: async.when(
        loading: () => const SizedBox.shrink(),
        error: (e, _) => ErrorState(message: e.toString()),
        data: (novels) {
          if (novels.isEmpty) {
            return _EmptyUpcoming(
              title: t.upcomingEmptyTitle,
              body: t.upcomingEmptyBody,
            );
          }
          final grouped = groupUpcoming(novels, now ?? DateTime.now());
          return ContentGutter(
            builder: (context, gutter) => ListView(
              padding: EdgeInsets.only(
                left: gutter,
                right: gutter,
                bottom: AppSpacing.xl,
              ),
              children: [
                // Fixed order regardless of which buckets exist, so the
                // list never reshuffles between refreshes.
                for (final bucket in UpcomingBucket.values)
                  if (grouped[bucket]?.isNotEmpty ?? false) ...[
                    AppSectionHeader(_bucketLabel(t, bucket)),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.lg,
                      ),
                      child: AppPanel(
                        children: [
                          for (final novel in grouped[bucket]!)
                            _UpcomingRow(novel: novel),
                        ],
                      ),
                    ),
                  ],
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    AppSpacing.lg,
                    AppSpacing.lg,
                    0,
                  ),
                  child: Text(
                    t.upcomingEstimateNote,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                      height: 1.5,
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  static String _bucketLabel(AppLocalizations t, UpcomingBucket b) =>
      switch (b) {
        UpcomingBucket.overdue => t.upcomingBucketOverdue,
        UpcomingBucket.today => t.upcomingBucketToday,
        UpcomingBucket.tomorrow => t.upcomingBucketTomorrow,
        UpcomingBucket.thisWeek => t.upcomingBucketThisWeek,
        UpcomingBucket.later => t.upcomingBucketLater,
      };
}

class _UpcomingRow extends StatelessWidget {
  const _UpcomingRow({required this.novel});

  final NovelEntity novel;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final interval = novel.fetchInterval;
    return AppListRow(
      title: novel.title,
      subtitle: interval == null
          ? null
          : (interval == 1
                ? t.upcomingEveryDay
                : t.upcomingEveryNDays(interval)),
      leading: SizedBox(
        width: 36,
        child: AspectRatio(
          aspectRatio: 3 / 4,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.card / 2),
            child: NovelCover(
              coverUrl: novel.coverUrl,
              title: novel.title,
              novelId: novel.id,
              memCacheWidth: 100,
            ),
          ),
        ),
      ),
      onTap: () => context.push('/novel/${novel.id}'),
    );
  }
}

class _EmptyUpcoming extends StatelessWidget {
  const _EmptyUpcoming({required this.title, required this.body});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.event_outlined,
              size: 48,
              color: scheme.onSurfaceVariant,
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              title,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              body,
              textAlign: TextAlign.center,
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}
