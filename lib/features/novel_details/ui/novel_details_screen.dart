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
import 'package:go_router/go_router.dart';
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

  /// Set of currently-selected chapter ids. Empty == normal mode; any
  /// member == selection mode (chip / AppBar swaps to the selection
  /// variant). Lives in screen state because it's purely UI — different
  /// users with the same novel data would have different selections.
  final Set<int> _selectedChapterIds = <int>{};
  bool get _isSelectionMode => _selectedChapterIds.isNotEmpty;

  Future<void> _refresh() async {
    await ref.read(novelDetailsProvider(widget.novelId).notifier).refresh();
  }

  Future<void> _toggleLibrary(bool current) async {
    await ref
        .read(novelDetailsProvider(widget.novelId).notifier)
        .setInLibrary(!current);
  }

  // ─── Selection-mode plumbing ────────────────────────────────────────

  void _toggleChapterSelection(int chapterId) {
    setState(() {
      if (_selectedChapterIds.contains(chapterId)) {
        _selectedChapterIds.remove(chapterId);
      } else {
        _selectedChapterIds.add(chapterId);
      }
    });
  }

  void _exitSelection() {
    if (_selectedChapterIds.isEmpty) return;
    setState(_selectedChapterIds.clear);
  }

  void _selectAll(List<ChapterEntity> chapters) {
    setState(() {
      _selectedChapterIds
        ..clear()
        ..addAll(chapters.map((c) => c.id));
    });
  }

  void _invertSelection(List<ChapterEntity> chapters) {
    setState(() {
      final allIds = chapters.map((c) => c.id).toSet();
      final inverted = allIds.difference(_selectedChapterIds);
      _selectedChapterIds
        ..clear()
        ..addAll(inverted);
    });
  }

  Future<void> _applyMarkRead(bool isRead) async {
    final ids = _selectedChapterIds.toList(growable: false);
    _exitSelection();
    await ref
        .read(novelDetailsProvider(widget.novelId).notifier)
        .setChaptersRead(ids, isRead);
  }

  Future<void> _applyBookmark(bool isBookmarked) async {
    final ids = _selectedChapterIds.toList(growable: false);
    _exitSelection();
    await ref
        .read(novelDetailsProvider(widget.novelId).notifier)
        .setChaptersBookmark(ids, isBookmarked);
  }

  Future<void> _applyMarkPreviousFromSelection() async {
    if (_selectedChapterIds.length != 1) return;
    final pivotId = _selectedChapterIds.first;
    _exitSelection();
    await ref
        .read(novelDetailsProvider(widget.novelId).notifier)
        .markPreviousChaptersRead(pivotId);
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

    // Stale selection entries (chapter ids no longer in `cached.chapters`,
    // e.g. after a refresh that removed a chapter) — drop them so the
    // selection AppBar's count stays honest.
    final liveIds = cached.chapters.map((c) => c.id).toSet();
    _selectedChapterIds.removeWhere((id) => !liveIds.contains(id));

    // Back-button while in selection mode exits selection instead of
    // popping the route.
    return PopScope(
      canPop: !_isSelectionMode,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _isSelectionMode) _exitSelection();
      },
      child: Scaffold(
        appBar: _isSelectionMode
            ? _buildSelectionAppBar(context, cached.chapters)
            : AppBar(title: Text(cached.novel.title)),
        bottomNavigationBar: _isSelectionMode
            ? _buildSelectionBottomBar(context, cached.chapters)
            : null,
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
                  delegate: SliverChildBuilderDelegate((ctx, i) {
                    final chapter = cached.chapters[i];
                    final selected = _selectedChapterIds.contains(chapter.id);
                    // Swipe gestures are disabled while in selection
                    // mode so they don't fight the tap-to-toggle path.
                    final notifier = ref.read(
                      novelDetailsProvider(widget.novelId).notifier,
                    );
                    return _ChapterRow(
                      chapter: chapter,
                      isSelected: selected,
                      onTap: () {
                        if (_isSelectionMode) {
                          _toggleChapterSelection(chapter.id);
                        } else {
                          context.push('/reader/${chapter.id}');
                        }
                      },
                      onLongPress: () => _toggleChapterSelection(chapter.id),
                      onSwipeMarkRead: _isSelectionMode
                          ? null
                          : () => notifier.setChapterRead(
                              chapter.id,
                              !chapter.isRead,
                            ),
                      onSwipeBookmark: _isSelectionMode
                          ? null
                          : () => notifier.setChapterBookmark(
                              chapter.id,
                              !chapter.isBookmarked,
                            ),
                    );
                  }, childCount: cached.chapters.length),
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// Slim selection-mode AppBar — close + count + overflow only. The
  /// main actions (Mark read / Mark unread / Bookmark / Mark previous /
  /// Download) live in the `BottomAppBar` (see [_buildSelectionBottomBar])
  /// where they fit better on mobile + tablet + desktop without
  /// crowding the top bar.
  AppBar _buildSelectionAppBar(
    BuildContext context,
    List<ChapterEntity> chapters,
  ) {
    final t = AppLocalizations.of(context);
    return AppBar(
      leading: IconButton(
        icon: const Icon(Icons.close),
        tooltip: t.chapterSelectionExit,
        onPressed: _exitSelection,
      ),
      title: Text(t.chapterSelectionTitle(_selectedChapterIds.length)),
      actions: [
        PopupMenuButton<_SelectionOverflowAction>(
          icon: const Icon(Icons.more_vert),
          onSelected: (action) {
            switch (action) {
              case _SelectionOverflowAction.selectAll:
                _selectAll(chapters);
              case _SelectionOverflowAction.invertSelection:
                _invertSelection(chapters);
            }
          },
          itemBuilder: (_) => [
            PopupMenuItem(
              value: _SelectionOverflowAction.selectAll,
              child: Text(t.chapterSelectionSelectAll),
            ),
            PopupMenuItem(
              value: _SelectionOverflowAction.invertSelection,
              child: Text(t.chapterSelectionInvert),
            ),
          ],
        ),
      ],
    );
  }

  /// Bottom action bar — visible only in selection mode. Holds the
  /// primary chapter actions (read, unread, bookmark toggle, mark
  /// previous, download placeholder). Wrapped in `SafeArea` so the
  /// row clears gesture insets on phones with home indicators.
  Widget _buildSelectionBottomBar(
    BuildContext context,
    List<ChapterEntity> chapters,
  ) {
    final t = AppLocalizations.of(context);
    final selectedChapters = chapters
        .where((c) => _selectedChapterIds.contains(c.id))
        .toList(growable: false);
    final allBookmarked =
        selectedChapters.isNotEmpty &&
        selectedChapters.every((c) => c.isBookmarked);
    final canMarkPrevious = _selectedChapterIds.length == 1;

    return BottomAppBar(
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          IconButton(
            icon: const Icon(Icons.check_circle_outline),
            tooltip: t.chapterActionMarkRead,
            onPressed: () => _applyMarkRead(true),
          ),
          IconButton(
            icon: const Icon(Icons.visibility_off_outlined),
            tooltip: t.chapterActionMarkUnread,
            onPressed: () => _applyMarkRead(false),
          ),
          IconButton(
            icon: Icon(
              allBookmarked
                  ? Icons.bookmark_remove_outlined
                  : Icons.bookmark_add_outlined,
            ),
            tooltip: allBookmarked
                ? t.chapterActionUnbookmark
                : t.chapterActionBookmark,
            onPressed: () => _applyBookmark(!allBookmarked),
          ),
          IconButton(
            icon: const Icon(Icons.checklist_outlined),
            tooltip: t.chapterActionMarkPreviousRead,
            onPressed: canMarkPrevious ? _applyMarkPreviousFromSelection : null,
          ),
          IconButton(
            icon: const Icon(Icons.download_outlined),
            tooltip: t.chapterActionDownload,
            onPressed: () {
              ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                SnackBar(
                  content: Text(t.chapterActionDownloadComing),
                  duration: const Duration(seconds: 2),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

/// Selection-mode overflow menu items. "Mark previous as read" used to
/// live here in v2 but moved to the BottomAppBar in v3 — keeping the
/// overflow short (Select all + Invert).
enum _SelectionOverflowAction { selectAll, invertSelection }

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
                      title: novel.title,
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

/// Renders a single chapter row in Novel Details.
///
/// Visual states:
///   - **Read**: title is line-through + dimmed.
///   - **Bookmarked**: trailing bookmark icon in the brand `primary` colour.
///   - **Reading (partial)**: thin `LinearProgressIndicator` under the row
///     when `0 < scrollPosition < 0.95 && !isRead`.
///   - **Selected**: `ListTile.selected = true` paints the row in
///     `primaryContainer`. Used while the parent is in multi-select mode.
///
/// Interactions are owned by the parent — this widget just renders and
/// delegates. When `onSwipeMarkRead`/`onSwipeBookmark` are non-null, the
/// row is wrapped in a `Dismissible` that lets the user swipe-toggle:
///   - **Swipe start → end** (LTR: rightward, RTL: leftward) toggles read
///   - **Swipe end → start** toggles bookmark
/// Both callbacks are passed `null` while the screen is in selection
/// mode so the swipe gestures don't fight the tap-to-toggle path.
class _ChapterRow extends StatelessWidget {
  const _ChapterRow({
    required this.chapter,
    required this.isSelected,
    required this.onTap,
    required this.onLongPress,
    this.onSwipeMarkRead,
    this.onSwipeBookmark,
  });

  final ChapterEntity chapter;
  final bool isSelected;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final VoidCallback? onSwipeMarkRead;
  final VoidCallback? onSwipeBookmark;

  static const double _partialReadThreshold = 0.95;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dimmed = chapter.isRead;
    final partial =
        !chapter.isRead &&
        chapter.scrollPosition > 0 &&
        chapter.scrollPosition < _partialReadThreshold;

    final subtitleParts = <String>[];
    if (chapter.dateUpload != null) {
      subtitleParts.add(_formatDate(context, chapter.dateUpload!));
    }

    Widget tile = ListTile(
      selected: isSelected,
      selectedTileColor: scheme.primaryContainer.withValues(alpha: 0.4),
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
      onTap: onTap,
      onLongPress: onLongPress,
    );

    // Wrap in Dismissible when swipe callbacks are provided (i.e., the
    // screen is NOT in selection mode). `confirmDismiss` returns false
    // so the row snaps back to its position after triggering the action.
    if (onSwipeMarkRead != null && onSwipeBookmark != null) {
      tile = Dismissible(
        key: ValueKey('chapter-row-${chapter.id}'),
        direction: DismissDirection.horizontal,
        background: _SwipeReveal(
          alignment: AlignmentDirectional.centerStart,
          color: scheme.primaryContainer,
          onColor: scheme.onPrimaryContainer,
          icon: Icons.check_circle_outline,
          label: AppLocalizations.of(context).chapterSwipeMarkRead,
          iconLeading: true,
        ),
        secondaryBackground: _SwipeReveal(
          alignment: AlignmentDirectional.centerEnd,
          color: scheme.secondaryContainer,
          onColor: scheme.onSecondaryContainer,
          icon: Icons.bookmark_add_outlined,
          label: AppLocalizations.of(context).chapterSwipeBookmark,
          iconLeading: false,
        ),
        confirmDismiss: (direction) async {
          if (direction == DismissDirection.startToEnd) {
            onSwipeMarkRead!();
          } else {
            onSwipeBookmark!();
          }
          // Snap back — we never actually want to remove the row from
          // the list. Drift stream updates pick up the DB change.
          return false;
        },
        child: tile,
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        tile,
        if (partial)
          Padding(
            padding: const EdgeInsets.only(
              left: AppSpacing.lg,
              right: AppSpacing.lg,
              bottom: AppSpacing.xs,
            ),
            child: LinearProgressIndicator(
              value: chapter.scrollPosition,
              minHeight: 2,
              backgroundColor: scheme.surfaceContainerHighest,
              color: scheme.primary,
            ),
          ),
      ],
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

/// Reveal painted behind a `Dismissible` chapter row during a swipe.
/// Icon + label aligned to the relevant edge, brand-tinted background.
/// Direction-aware via `AlignmentDirectional`.
class _SwipeReveal extends StatelessWidget {
  const _SwipeReveal({
    required this.alignment,
    required this.color,
    required this.onColor,
    required this.icon,
    required this.label,
    required this.iconLeading,
  });

  final AlignmentGeometry alignment;
  final Color color;
  final Color onColor;
  final IconData icon;
  final String label;
  final bool iconLeading;

  @override
  Widget build(BuildContext context) {
    final iconWidget = Icon(icon, color: onColor);
    final labelWidget = Text(
      label,
      style: Theme.of(context).textTheme.labelLarge?.copyWith(color: onColor),
    );
    return Container(
      color: color,
      alignment: alignment,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: iconLeading
            ? [iconWidget, const SizedBox(width: AppSpacing.sm), labelWidget]
            : [labelWidget, const SizedBox(width: AppSpacing.sm), iconWidget],
      ),
    );
  }
}
