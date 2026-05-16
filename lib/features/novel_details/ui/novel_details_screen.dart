// Novel Details screen — Phase 4.3.
//
// Full-screen route (outside the shell, per ARCHITECTURE.md §16.5) at
// `/novel/:novelId`. Reached by tapping a `NovelCard` in Source Detail —
// the tap handler calls `NovelLookupService.findOrCreate(...)` to ensure
// a `novels` row exists, then pushes here with the stable int id.
//
// Layout (CustomScrollView):
//   - Header sliver: 120-dp cover + title/author/status + genre chips
//   - Add-to-library button row
//   - Collapsible description section
//   - Chapter list (sliver list)
//
// Error UX (per memory/feedback_error_ux.md — cache-aware degradation):
//   - First load fails → inline `ErrorState`
//   - Refresh fails with cached data → snackbar + Retry, keep prior view
//
// Tapping a chapter row currently shows a placeholder SnackBar — the
// Reader lands in Phase 3.

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/database/database.dart';
import '../../../core/theme/spacing.dart';
import '../../../core/theme/theme_tokens.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../widgets/adaptive/adaptive.dart';
import '../../../widgets/error_state.dart';
import '../../../widgets/novel_cover.dart';
import '../data/novel_details_notifier.dart';

class NovelDetailsScreen extends ConsumerStatefulWidget {
  const NovelDetailsScreen({super.key, required this.novelId});

  final int novelId;

  @override
  ConsumerState<NovelDetailsScreen> createState() => _NovelDetailsScreenState();
}

class _NovelDetailsScreenState extends ConsumerState<NovelDetailsScreen> {
  bool _descriptionExpanded = false;

  Future<void> _refresh() async {
    await ref.read(novelDetailsProvider(widget.novelId).notifier).refresh();
  }

  Future<void> _toggleLibrary(bool current) async {
    await ref
        .read(novelDetailsProvider(widget.novelId).notifier)
        .setInLibrary(!current);
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final asyncState = ref.watch(novelDetailsProvider(widget.novelId));

    // Cache-aware: when refresh fails AND prior data exists, snackbar.
    ref.listen<AsyncValue<NovelDetailsState>>(
      novelDetailsProvider(widget.novelId),
      (prev, next) {
        if (next.hasError && next.valueOrNull != null) {
          ScaffoldMessenger.maybeOf(context)?.showSnackBar(
            SnackBar(
              content: Text(t.novelDetailsRefreshFailed),
              action: SnackBarAction(
                label: t.sourceDetailRetry,
                onPressed: _refresh,
              ),
            ),
          );
        }
      },
    );

    final cached = asyncState.valueOrNull;

    if (asyncState.hasError && cached == null) {
      return Scaffold(
        appBar: AppBar(),
        body: ErrorState(
          message: t.novelDetailsLoadFailed,
          details: asyncState.error.toString(),
          retryLabel: t.sourceDetailRetry,
          onRetry: _refresh,
        ),
      );
    }

    if (cached == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: AdaptiveProgressIndicator()),
      );
    }

    return Scaffold(
      appBar: AppBar(title: Text(cached.novel.title)),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: _Header(
                novel: cached.novel,
                onToggleLibrary: () => _toggleLibrary(cached.novel.inLibrary),
              ),
            ),
            SliverToBoxAdapter(
              child: _DescriptionSection(
                description: cached.novel.description,
                expanded: _descriptionExpanded,
                onToggle: () => setState(
                  () => _descriptionExpanded = !_descriptionExpanded,
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: _ChaptersHeader(count: cached.chapters.length),
            ),
            if (cached.chapters.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.xl),
                  child: Center(
                    child: Text(
                      t.novelDetailsNoChapters,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
              )
            else
              SliverList(
                delegate: SliverChildBuilderDelegate(
                  (ctx, i) => _ChapterRow(chapter: cached.chapters[i]),
                  childCount: cached.chapters.length,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// ─── Header (cover + metadata + add-to-library) ──────────────────────

class _Header extends StatelessWidget {
  const _Header({required this.novel, required this.onToggleLibrary});

  final NovelEntity novel;
  final VoidCallback onToggleLibrary;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final genres = _decodeGenres(novel.genres);

    return Padding(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 120,
                child: AspectRatio(
                  aspectRatio: 3 / 4,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(AppRadius.card),
                    child: NovelCover(
                      coverUrl: novel.coverUrl,
                      memCacheWidth: 480,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.lg),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      novel.title,
                      style: Theme.of(context).textTheme.titleLarge,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (novel.author != null && novel.author!.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        novel.author!,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                    const SizedBox(height: AppSpacing.sm),
                    _StatusBadge(status: novel.status),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          // Add-to-library / In-library toggle button — full width so it
          // anchors the header.
          SizedBox(
            width: double.infinity,
            child: novel.inLibrary
                ? FilledButton.tonalIcon(
                    icon: const Icon(Icons.bookmark),
                    label: Text(t.novelDetailsInLibrary),
                    onPressed: onToggleLibrary,
                  )
                : FilledButton.icon(
                    icon: const Icon(Icons.bookmark_add_outlined),
                    label: Text(t.novelDetailsAddToLibrary),
                    onPressed: onToggleLibrary,
                  ),
          ),
          if (genres.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.lg),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.xs,
              children: [for (final g in genres) _GenreChip(label: g)],
            ),
          ],
        ],
      ),
    );
  }

  static List<String> _decodeGenres(String? raw) {
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) return decoded.cast<String>();
    } catch (_) {
      /* fall through */
    }
    return const [];
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.status});

  final String? status;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final label = switch (status?.toLowerCase()) {
      'ongoing' => t.novelStatusOngoing,
      'completed' => t.novelStatusCompleted,
      'hiatus' => t.novelStatusHiatus,
      _ => t.novelStatusUnknown,
    };
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: scheme.secondaryContainer,
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
      child: Text(
        label,
        style: Theme.of(
          context,
        ).textTheme.labelSmall?.copyWith(color: scheme.onSecondaryContainer),
      ),
    );
  }
}

class _GenreChip extends StatelessWidget {
  const _GenreChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Chip(
      label: Text(label),
      visualDensity: VisualDensity.compact,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
    );
  }
}

// ─── Description (collapsible) ────────────────────────────────────────

class _DescriptionSection extends StatelessWidget {
  const _DescriptionSection({
    required this.description,
    required this.expanded,
    required this.onToggle,
  });

  final String? description;
  final bool expanded;
  final VoidCallback onToggle;

  static const int _collapsedMaxLines = 4;

  @override
  Widget build(BuildContext context) {
    if (description == null || description!.trim().isEmpty) {
      return const SizedBox.shrink();
    }
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        0,
        AppSpacing.lg,
        AppSpacing.lg,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            t.novelDetailsDescription,
            style: Theme.of(
              context,
            ).textTheme.titleSmall?.copyWith(color: scheme.outline),
          ),
          const SizedBox(height: AppSpacing.sm),
          AnimatedSize(
            duration: AppMotion.short,
            curve: AppMotion.easeOut,
            alignment: Alignment.topCenter,
            child: Text(
              description!,
              maxLines: expanded ? null : _collapsedMaxLines,
              overflow: expanded ? TextOverflow.visible : TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ),
          // Only show the toggle if the description is long enough to
          // benefit. We approximate "long enough" as > 200 chars — a
          // perfect calculation would need a TextPainter measurement.
          if (description!.length > 200)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton(
                onPressed: onToggle,
                style: TextButton.styleFrom(
                  padding: EdgeInsets.zero,
                  minimumSize: const Size(0, 32),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: Text(
                  expanded ? t.novelDetailsCollapse : t.novelDetailsExpand,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// ─── Chapters section ────────────────────────────────────────────────

class _ChaptersHeader extends StatelessWidget {
  const _ChaptersHeader({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.sm,
        AppSpacing.lg,
        AppSpacing.sm,
      ),
      child: Row(
        children: [
          Text(
            t.novelDetailsChapters,
            style: Theme.of(context).textTheme.titleSmall,
          ),
          const SizedBox(width: AppSpacing.sm),
          if (count > 0)
            Text(
              '$count',
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: scheme.outline),
            ),
        ],
      ),
    );
  }
}

class _ChapterRow extends StatelessWidget {
  const _ChapterRow({required this.chapter});

  final ChapterEntity chapter;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final dimmed = chapter.isRead;
    final subtitleParts = <String>[];
    if (chapter.dateUpload != null) {
      subtitleParts.add(_formatDate(context, chapter.dateUpload!));
    }
    return ListTile(
      title: Text(
        chapter.name,
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
          color: dimmed ? scheme.outline : null,
          decoration: dimmed ? TextDecoration.lineThrough : null,
        ),
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: subtitleParts.isEmpty
          ? null
          : Text(
              subtitleParts.join(' · '),
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
            ),
      trailing: chapter.isBookmarked
          ? Icon(Icons.bookmark, color: scheme.primary)
          : null,
      onTap: () {
        // Phase 3 will navigate to /reader/:chapterId.
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(t.novelDetailsReaderComing),
            duration: const Duration(seconds: 2),
          ),
        );
      },
    );
  }

  static String _formatDate(BuildContext context, DateTime date) {
    final locale = Localizations.localeOf(context).toString();
    try {
      return DateFormat.yMMMd(locale).format(date);
    } catch (_) {
      // intl may not have the locale's date pattern bundled; fall back.
      return DateFormat.yMMMd().format(date);
    }
  }
}
