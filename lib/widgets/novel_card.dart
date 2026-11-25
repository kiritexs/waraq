// Reusable novel card. Used by Source Detail (Phase 4.2), Library
// (4.4), Search, and Migrate (Phase 8). ARCHITECTURE.md §18.2:
// 3:4 cover, 2-line title, optional unread + downloaded badges
// overlaid on the cover (top-end corner).
//
// In selection mode the card draws a primary-tinted overlay + check
// mark — invoked by long-press in Library's multi-select.

import 'package:material_ui/material_ui.dart';

import '../core/theme/spacing.dart';
import 'novel_cover.dart';

class NovelCard extends StatelessWidget {
  const NovelCard({
    super.key,
    required this.title,
    this.coverUrl,
    this.novelId,
    this.onTap,
    this.onLongPress,
    this.unreadCount = 0,
    this.downloadedCount = 0,
    this.selected = false,
    this.inLibrary = false,
  });

  final String title;
  final String? coverUrl;

  /// Optional `novels.id` — forwarded to [NovelCover] so library cards
  /// render the locally-saved cover (offline-proof) when one exists.
  /// Browse-result cards have no novels row yet and leave this null.
  final int? novelId;

  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  /// Number of unread chapters → renders an accent pill badge in the
  /// top-trailing corner with the count. 0 → no badge.
  final int unreadCount;

  /// Number of downloaded chapters → renders a small "downloaded"
  /// pill badge in the top-leading corner. 0 → no badge.
  final int downloadedCount;

  /// When true (Library multi-select mode), the cover gets a
  /// primary-tinted overlay + checkmark.
  final bool selected;

  /// When true (browse results: this `(sourceId, url)` already has a
  /// `novels` row with `in_library = true`), a small filled bookmark
  /// glyph paints in the top-trailing corner — Tachiyomi-style. Reads
  /// as "you already have this saved". Mutually exclusive with the
  /// unread badge in practice — library cards never show one, browse
  /// cards never show the other.
  final bool inLibrary;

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
            // Cover takes the remaining cell height (Expanded) rather than
            // a rigid 3:4 AspectRatio. A grid cell whose height is a hair
            // short of cover(3:4) + 2-line title overflowed by sub-pixel
            // amounts; letting the cover shrink to fit removes that. The
            // cover image is BoxFit.cover so a slightly-off ratio still
            // fills cleanly.
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  NovelCover(
                    coverUrl: coverUrl,
                    title: title,
                    novelId: novelId,
                  ),
                  if (unreadCount > 0)
                    PositionedDirectional(
                      top: 6,
                      end: 6,
                      child: _UnreadBadge(count: unreadCount),
                    ),
                  if (inLibrary && unreadCount == 0)
                    const PositionedDirectional(
                      top: 6,
                      end: 6,
                      child: _InLibraryMark(),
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

class _InLibraryMark extends StatelessWidget {
  const _InLibraryMark();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // 22dp circular disc with a filled bookmark glyph — Tachiyomi /
    // Mihon convention. Reads as "saved" at a glance.
    return Container(
      width: 24,
      height: 24,
      decoration: BoxDecoration(
        color: scheme.primary,
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.22), blurRadius: 4),
        ],
      ),
      alignment: Alignment.center,
      child: Icon(Icons.bookmark, size: 14, color: scheme.onPrimary),
    );
  }
}

class _DownloadedBadge extends StatelessWidget {
  const _DownloadedBadge({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // Pill matches the unread badge so the two corner indicators read
    // as a pair. Tertiary container keeps it visually distinct from
    // the primary unread pill without competing for attention.
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: scheme.tertiaryContainer,
        borderRadius: BorderRadius.circular(999),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.18), blurRadius: 4),
        ],
      ),
      constraints: const BoxConstraints(minWidth: 20, minHeight: 20),
      alignment: Alignment.center,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.download_done,
            size: 11,
            color: scheme.onTertiaryContainer,
          ),
          const SizedBox(width: 3),
          Text(
            count > 99 ? '99+' : '$count',
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: scheme.onTertiaryContainer,
              fontWeight: FontWeight.w700,
              letterSpacing: 0,
            ),
          ),
        ],
      ),
    );
  }
}
