// Reusable novel card. Used by Source Detail (Phase 4.2), Library
// (4.4), Search, and Migrate (Phase 8). ARCHITECTURE.md §18.2:
// 3:4 cover, 2-line title, optional unread + downloaded badges
// overlaid on the cover (top-end corner).
//
// In selection mode the card draws a primary-tinted overlay + check
// mark — invoked by long-press in Library's multi-select.

import 'package:flutter/material.dart';

import '../core/theme/spacing.dart';
import 'novel_cover.dart';

class NovelCard extends StatelessWidget {
  const NovelCard({
    super.key,
    required this.title,
    this.coverUrl,
    this.onTap,
    this.onLongPress,
    this.unreadCount = 0,
    this.downloadedCount = 0,
    this.selected = false,
  });

  final String title;
  final String? coverUrl;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  /// Number of unread chapters → renders an accent pill badge in the
  /// top-trailing corner with the count. 0 → no badge.
  final int unreadCount;

  /// Number of downloaded chapters → renders a small "downloaded"
  /// icon badge in the top-leading corner. 0 → no badge.
  final int downloadedCount;

  /// When true (Library multi-select mode), the cover gets a
  /// primary-tinted overlay + checkmark.
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AspectRatio(
              aspectRatio: 3 / 4,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  NovelCover(coverUrl: coverUrl, title: title),
                  if (unreadCount > 0)
                    PositionedDirectional(
                      top: 6,
                      end: 6,
                      child: _UnreadBadge(count: unreadCount),
                    ),
                  if (downloadedCount > 0)
                    PositionedDirectional(
                      top: 6,
                      start: 6,
                      child: _DownloadedBadge(count: downloadedCount),
                    ),
                  if (selected)
                    Container(
                      color: scheme.primary.withValues(alpha: 0.45),
                      alignment: Alignment.center,
                      child: Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: scheme.primary,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.check,
                          color: scheme.onPrimary,
                          size: 22,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.sm,
                vertical: AppSpacing.sm,
              ),
              child: Text(
                title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _UnreadBadge extends StatelessWidget {
  const _UnreadBadge({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: scheme.primary,
        borderRadius: BorderRadius.circular(999),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.18), blurRadius: 4),
        ],
      ),
      constraints: const BoxConstraints(minWidth: 20, minHeight: 20),
      alignment: Alignment.center,
      child: Text(
        count > 99 ? '99+' : '$count',
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: scheme.onPrimary,
          fontWeight: FontWeight.w700,
          letterSpacing: 0,
        ),
      ),
    );
  }
}

class _DownloadedBadge extends StatelessWidget {
  const _DownloadedBadge({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: 20,
      height: 20,
      decoration: BoxDecoration(
        color: scheme.surface.withValues(alpha: 0.92),
        shape: BoxShape.circle,
        border: Border.all(color: scheme.outlineVariant, width: 0.6),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.12), blurRadius: 4),
        ],
      ),
      child: Icon(Icons.download_done, size: 12, color: scheme.onSurface),
    );
  }
}
