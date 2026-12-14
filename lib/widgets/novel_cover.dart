// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Reusable cover image. Used by `NovelCard` (grid tile),
// `NovelDetailsScreen` header, History/Updates row thumbnails, and the
// Migrate match preview later.
//
// Source priority:
//   1. Saved local file (library novels persist covers to app storage
//      via `CoverStorageService` — offline-proof, gallery-invisible)
//   2. `coverUrl` over the network via `cached_network_image`
//   3. Refined initials placeholder (null URL / load error)
//
// `memCacheWidth` caps the decoded image size so a large novel-details
// cover doesn't allocate megabytes for a small grid tile. Pick roughly
// 2× the maximum display width to handle hi-DPI screens.

import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../core/covers/cover_storage_service.dart';
import 'guarded_network_image.dart';

class NovelCover extends ConsumerWidget {
  const NovelCover({
    super.key,
    this.coverUrl,
    this.title,
    this.novelId,
    this.memCacheWidth = 280,
  });

  final String? coverUrl;

  /// Optional. When supplied AND no cover image renders (null URL or
  /// network error), the placeholder shows the first 1-2 character
  /// initials instead of a generic icon. Looks like a book spine
  /// thumbnail; matches the Apple Books / Goodreads aesthetic.
  final String? title;

  /// Optional `novels.id`. When supplied and a locally-saved cover
  /// exists for it (library novels persist covers on add-to-library),
  /// the local file renders instead of fetching [coverUrl] — instant
  /// and fully offline. Browse-result cards (no novels row yet) leave
  /// this null and go straight to the network path.
  final int? novelId;

  /// Maximum decoded width in physical pixels. Defaults to 280 — fine
  /// for grid tiles. Override to ~480 for a Novel Details header cover
  /// on hi-DPI screens.
  final int memCacheWidth;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (novelId != null) {
      // `valueOrNull` keeps this null until the service finishes init
      // (or forever in widget tests where path_provider is absent) —
      // both degrade to the network path below.
      final covers = ref.watch(coverStorageProvider).valueOrNull;
      if (covers != null) {
        // Rebuild on the service's `revision` so a cover saved DURING
        // this session (add-to-library / refresh / backfill) flips the
        // card from network → local without an app restart. The
        // `_saved` mutation alone is invisible to Riverpod.
        return ValueListenableBuilder<int>(
          valueListenable: covers.revision,
          builder: (context, _, _) {
            final localPath = covers.localPathFor(novelId!);
            if (localPath == null) return _network();
            return Image.file(
              File(localPath),
              fit: BoxFit.cover,
              cacheWidth: memCacheWidth,
              // Corrupt/partial file (e.g. the source served an HTML
              // error page that got saved) → fall through to the network
              // image rather than a broken-image glyph.
              errorBuilder: (_, _, _) => _network(),
            );
          },
        );
      }
    }
    return _network();
  }

  Widget _network() {
    if (coverUrl == null || coverUrl!.isEmpty) {
      return _Placeholder(title: title);
    }
    return GuardedNetworkImage(
      url: coverUrl!,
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
