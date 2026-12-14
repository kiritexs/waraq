// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Full-screen, pinch-to-zoom cover preview. Opened by tapping a novel
// cover. Resolves the image the SAME way [NovelCover] does — saved local
// file first (offline-proof for library novels), then the network URL — so
// what you tap is what you zoom.
//
// Dismiss by tapping anywhere, the close button, or system back. Kept in
// `lib/widgets/` so any cover (details header now; card long-press, reader,
// etc. later) can reuse it.

import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/covers/cover_storage_service.dart';
import 'guarded_network_image.dart';

/// Pushes a full-screen zoomable preview of a novel cover. Resolution
/// mirrors [NovelCover]: [novelId]'s saved local file if present, else
/// [coverUrl]. [heroTag] (when given) animates the flight from the tapped
/// thumbnail. No-ops when there's nothing to show.
Future<void> showCoverPreview(
  BuildContext context, {
  int? novelId,
  String? coverUrl,
  String? title,
  Object? heroTag,
}) {
  return Navigator.of(context, rootNavigator: true).push(
    PageRouteBuilder<void>(
      // Non-opaque so the scrim fades over the details screen behind it.
      opaque: false,
      barrierColor: Colors.black87,
      barrierDismissible: true,
      fullscreenDialog: true,
      transitionDuration: const Duration(milliseconds: 220),
      reverseTransitionDuration: const Duration(milliseconds: 160),
      pageBuilder: (_, animation, _) => FadeTransition(
        opacity: animation,
        child: _CoverPreviewScreen(
          novelId: novelId,
          coverUrl: coverUrl,
          title: title,
          heroTag: heroTag,
        ),
      ),
    ),
  );
}

/// Max decode width for the full-screen preview, in physical pixels.
///
/// Cover URLs come from untrusted plugin-scraped pages, and this view used
/// to decode at FULL resolution "so zooming stays crisp" — which means a
/// source serving a 20000x20000 image allocates gigabytes and OOM-kills
/// the app (a decoded bitmap is 4 bytes per pixel regardless of how small
/// the compressed file is). 1600 px stays sharp through the viewer's 5x
/// zoom on any realistic screen while capping a single decode at ~14 MB.
const int _kPreviewDecodeWidth = 1600;

class _CoverPreviewScreen extends ConsumerWidget {
  const _CoverPreviewScreen({
    this.novelId,
    this.coverUrl,
    this.title,
    this.heroTag,
  });

  final int? novelId;
  final String? coverUrl;
  final String? title;
  final Object? heroTag;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    Widget image = _resolveImage(ref);
    if (heroTag != null) {
      image = Hero(tag: heroTag!, child: image);
    }

    return Scaffold(
      backgroundColor: Colors.black.withValues(alpha: 0.92),
      body: Stack(
        children: [
          // Tap anywhere to dismiss; pinch/drag zooms + pans. A plain tap
          // (no movement) falls through to onTap since InteractiveViewer's
          // scale recogniser only engages on a drag/second pointer.
          Positioned.fill(
            child: GestureDetector(
              onTap: () => Navigator.of(context).maybePop(),
              child: InteractiveViewer(
                minScale: 1,
                maxScale: 5,
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Semantics(
                      label: title == null ? 'Cover' : 'Cover: $title',
                      image: true,
                      child: image,
                    ),
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            top: 0,
            right: 0,
            child: SafeArea(
              child: IconButton(
                icon: const Icon(Icons.close),
                color: Colors.white,
                tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                onPressed: () => Navigator.of(context).maybePop(),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _resolveImage(WidgetRef ref) {
    if (novelId != null) {
      final covers = ref.watch(coverStorageProvider).valueOrNull;
      final localPath = covers?.localPathFor(novelId!);
      if (localPath != null) {
        return Image.file(
          File(localPath),
          fit: BoxFit.contain,
          // Bounded decode — see [_kPreviewDecodeWidth].
          cacheWidth: _kPreviewDecodeWidth,
          // Corrupt/partial local file → try the network instead.
          errorBuilder: (_, _, _) => _networkImage(),
        );
      }
    }
    return _networkImage();
  }

  Widget _networkImage() {
    if (coverUrl == null || coverUrl!.isEmpty) return const _PreviewFallback();
    return GuardedNetworkImage(
      url: coverUrl!,
      fit: BoxFit.contain,
      // Bounded decode — see [_kPreviewDecodeWidth].
      memCacheWidth: _kPreviewDecodeWidth,
      placeholder: (_, _) => const Center(
        child: SizedBox(
          width: 32,
          height: 32,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      ),
      errorWidget: (_, _, _) => const _PreviewFallback(),
    );
  }
}

class _PreviewFallback extends StatelessWidget {
  const _PreviewFallback();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Icon(Icons.broken_image_outlined, color: Colors.white54, size: 64),
    );
  }
}
