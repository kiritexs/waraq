// Reusable cover image. Used by `NovelCard` (small grid tile) and the
// `NovelDetailsScreen` header (larger primary image), and will be reused
// by Library cards, Reader chapter-end card, and the Migrate match
// preview later.
//
// Renders one of three states:
//   - `coverUrl` is null/empty → fallback (book icon over a brand-tinted box)
//   - `coverUrl` is loading    → brand-tinted placeholder box
//   - `coverUrl` errored       → fallback
//
// `memCacheWidth` caps the decoded image size so a large novel-details
// cover doesn't allocate megabytes for a 280-px-wide grid tile. Pick
// roughly 2× the maximum display width to handle hi-DPI screens.

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

class NovelCover extends StatelessWidget {
  const NovelCover({super.key, this.coverUrl, this.memCacheWidth = 280});

  final String? coverUrl;

  /// Maximum decoded width in physical pixels. Defaults to 280 — fine
  /// for grid tiles. Override to ~480 for a Novel Details header cover
  /// on hi-DPI screens.
  final int memCacheWidth;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    if (coverUrl == null || coverUrl!.isEmpty) {
      return _Fallback(scheme: scheme);
    }
    return CachedNetworkImage(
      imageUrl: coverUrl!,
      fit: BoxFit.cover,
      placeholder: (_, _) => _Placeholder(scheme: scheme),
      errorWidget: (_, _, _) => _Fallback(scheme: scheme),
      memCacheWidth: memCacheWidth,
    );
  }
}

class _Placeholder extends StatelessWidget {
  const _Placeholder({required this.scheme});

  final ColorScheme scheme;

  @override
  Widget build(BuildContext context) {
    return Container(color: scheme.primaryContainer.withValues(alpha: 0.4));
  }
}

class _Fallback extends StatelessWidget {
  const _Fallback({required this.scheme});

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
