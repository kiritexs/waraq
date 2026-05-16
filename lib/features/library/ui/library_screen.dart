// Library tab — Phase 4.4.
//
// Watches `libraryNovelsProvider` (Drift stream of novels with
// `inLibrary = true`). Renders a responsive grid of `NovelCard`s; tap
// pushes the same `/novel/:novelId` route as Source Detail. Drift's
// reactive query means library updates live the moment the user toggles
// "Add to library" on a Novel Details screen — no refresh button needed.
//
// MVP scope: grid + empty state. Polish deferred to follow-up iterations
// (per ARCHITECTURE.md §18):
//   - Grid/list view toggle
//   - Categories TabBar + per-category sort/filter
//   - Filter sheet (read status, downloaded, completion, language, source)
//   - Sort sheet (title / last read / last update / date added / unread)
//   - Long-press → multi-select action bar
//   - Search affordance (same expandable pattern as Extensions / Source Detail)
//   - Unread + downloaded badges (need Phase 3 reader + Phase 6 downloads)

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/database/database.dart';
import '../../../core/theme/spacing.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../widgets/adaptive/adaptive.dart';
import '../../../widgets/error_state.dart';
import '../../../widgets/novel_card.dart';
import '../data/library_providers.dart';

class LibraryScreen extends ConsumerWidget {
  const LibraryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final asyncNovels = ref.watch(libraryNovelsProvider);

    return Scaffold(
      appBar: AppBar(title: Text(t.tabLibrary)),
      body: asyncNovels.when(
        loading: () => const Center(child: AdaptiveProgressIndicator()),
        error: (e, _) => ErrorState(
          message: t.libraryLoadFailed,
          details: e.toString(),
          retryLabel: t.sourceDetailRetry,
          onRetry: () => ref.invalidate(libraryNovelsProvider),
        ),
        data: (novels) {
          if (novels.isEmpty) return const _LibraryEmptyState();
          return _LibraryGrid(novels: novels);
        },
      ),
    );
  }
}

class _LibraryGrid extends StatelessWidget {
  const _LibraryGrid({required this.novels});

  final List<NovelEntity> novels;

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      padding: const EdgeInsets.all(AppSpacing.lg),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 160,
        mainAxisSpacing: AppSpacing.md,
        crossAxisSpacing: AppSpacing.md,
        childAspectRatio: 0.55,
      ),
      itemCount: novels.length,
      itemBuilder: (ctx, i) {
        final novel = novels[i];
        return NovelCard(
          title: novel.title,
          coverUrl: novel.coverUrl,
          onTap: () => ctx.push('/novel/${novel.id}'),
        );
      },
    );
  }
}

class _LibraryEmptyState extends StatelessWidget {
  const _LibraryEmptyState();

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
            Icon(Icons.bookmarks_outlined, size: 64, color: scheme.outline),
            const SizedBox(height: AppSpacing.lg),
            Text(
              t.libraryEmptyTitle,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              t.libraryEmptySubtitle,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.lg),
            FilledButton.icon(
              icon: const Icon(Icons.explore_outlined),
              label: Text(t.libraryBrowseSources),
              onPressed: () => GoRouter.of(context).go('/browse'),
            ),
          ],
        ),
      ),
    );
  }
}
