// Reusable cover image. Used by `NovelCard` (grid tile),
// `NovelDetailsScreen` header, History/Updates row thumbnails, and the
// Migrate match preview later.
//
// Three states:
//   - `coverUrl` is null/empty → refined initials placeholder
//   - `coverUrl` is loading    → bare neutral placeholder (no brand tint)
//   - `coverUrl` errored       → refined initials placeholder
//
// `memCacheWidth` caps the decoded image size so a large novel-details
// cover doesn't allocate megabytes for a small grid tile. Pick roughly
// 2× the maximum display width to handle hi-DPI screens.

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class NovelCover extends StatelessWidget {
  const NovelCover({
    super.key,
    this.coverUrl,
    this.title,
    this.memCacheWidth = 280,
  });

  final String? coverUrl;

  /// Optional. When supplied AND no cover image renders (null URL or
  /// network error), the placeholder shows the first 1-2 character
  /// initials instead of a generic icon. Looks like a book spine
  /// thumbnail; matches the Apple Books / Goodreads aesthetic.
  final String? title;

  /// Maximum decoded width in physical pixels. Defaults to 280 — fine
  /// for grid tiles. Override to ~480 for a Novel Details header cover
  /// on hi-DPI screens.
  final int memCacheWidth;

  @override
  Widget build(BuildContext context) {
    if (coverUrl == null || coverUrl!.isEmpty) {
      return _Placeholder(title: title);
    }
    return CachedNetworkImage(
      imageUrl: coverUrl!,
      fit: BoxFit.cover,
      placeholder: (_, _) => const _LoadingShimmer(),
      errorWidget: (_, _, _) => _Placeholder(title: title),
      memCacheWidth: memCacheWidth,
    );
  }
}

/// Bare neutral surface while the network image loads. No brand
/// tint — keeps focus on the content that's coming.
class _LoadingShimmer extends StatelessWidget {
  const _LoadingShimmer();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(color: scheme.surfaceContainerHigh);
  }
}

/// High-end placeholder: a stack of two neutral tones for paper
/// depth, a hair top-edge "page" line, and the title's first letter
/// in a large display font centred. When [title] is null, falls back
/// to a small "—" mark instead of a book icon (icons read as
/// "broken state"; a mark reads as "intentional minimal").
class _Placeholder extends StatelessWidget {
  const _Placeholder({this.title});

  final String? title;

  String get _initial {
    final t = title?.trim();
    if (t == null || t.isEmpty) return '—';
    // Strip leading "The "/"A "/"An " articles so "The Iron Vow"
    // shows "I" not "T".
    final stripped = t
        .replaceFirst(RegExp(r'^(the|a|an)\s+', caseSensitive: false), '')
        .trim();
    if (stripped.isEmpty) return '—';
    return stripped.characters.first.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        // Subtle gradient so a flat color doesn't make the whole grid
        // feel dead.  Tones are picked from the neutral palette only.
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [scheme.surfaceContainerHigh, scheme.surfaceContainerLow],
        ),
        // Inset hair border — feels like a stitched book spine.
        border: Border.all(color: scheme.outlineVariant, width: 0.6),
      ),
      child: LayoutBuilder(
        builder: (context, c) {
          // Scale the initial to the available height so tiny History
          // thumbnails don't render an oversized glyph.
          final size = c.maxHeight.clamp(40.0, 120.0) * 0.42;
          return Center(
            child: Text(
              _initial,
              textAlign: TextAlign.center,
              style: GoogleFonts.lora(
                fontSize: size,
                fontWeight: FontWeight.w500,
                color: scheme.onSurfaceVariant.withValues(alpha: 0.55),
                height: 1,
                letterSpacing: -1,
              ),
            ),
          );
        },
      ),
    );
  }
}
