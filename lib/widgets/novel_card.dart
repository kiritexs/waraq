// Reusable novel card. Used by Source Detail (Phase 4.2) and will be reused
// by Library (4.4), Search, and Migrate (Phase 8). Per ARCHITECTURE.md
// §18.2: 3:4 cover, 2-line title, optional badges (added when Library needs
// them — keep slots minimal for now).

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../core/theme/spacing.dart';

class NovelCard extends StatelessWidget {
  const NovelCard({super.key, required this.title, this.coverUrl, this.onTap});

  final String title;
  final String? coverUrl;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AspectRatio(
              aspectRatio: 3 / 4,
              child: _Cover(coverUrl: coverUrl, scheme: scheme),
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

class _Cover extends StatelessWidget {
  const _Cover({required this.coverUrl, required this.scheme});

  final String? coverUrl;
  final ColorScheme scheme;

  @override
  Widget build(BuildContext context) {
    if (coverUrl == null || coverUrl!.isEmpty) {
      return _CoverFallback(scheme: scheme);
    }
    return CachedNetworkImage(
      imageUrl: coverUrl!,
      fit: BoxFit.cover,
      placeholder: (_, _) => _CoverPlaceholder(scheme: scheme),
      errorWidget: (_, _, _) => _CoverFallback(scheme: scheme),
      // Cap decode size — covers display ≤ ~280 px wide on the largest grid.
      memCacheWidth: 280,
    );
  }
}

class _CoverPlaceholder extends StatelessWidget {
  const _CoverPlaceholder({required this.scheme});

  final ColorScheme scheme;

  @override
  Widget build(BuildContext context) {
    return Container(color: scheme.primaryContainer.withValues(alpha: 0.4));
  }
}

class _CoverFallback extends StatelessWidget {
  const _CoverFallback({required this.scheme});

  final ColorScheme scheme;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: scheme.primaryContainer.withValues(alpha: 0.4),
      alignment: Alignment.center,
      child: Icon(
        Icons.menu_book_outlined,
        size: 36,
        color: scheme.onPrimaryContainer.withValues(alpha: 0.7),
      ),
    );
  }
}
