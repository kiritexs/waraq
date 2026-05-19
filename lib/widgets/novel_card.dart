// Reusable novel card. Used by Source Detail (Phase 4.2) and will be reused
// by Library (4.4), Search, and Migrate (Phase 8). Per ARCHITECTURE.md
// §18.2: 3:4 cover, 2-line title, optional badges (added when Library needs
// them — keep slots minimal for now).

import 'package:flutter/material.dart';

import '../core/theme/spacing.dart';
import 'novel_cover.dart';

class NovelCard extends StatelessWidget {
  const NovelCard({super.key, required this.title, this.coverUrl, this.onTap});

  final String title;
  final String? coverUrl;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AspectRatio(
              aspectRatio: 3 / 4,
              child: NovelCover(coverUrl: coverUrl, title: title),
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
