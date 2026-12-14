// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// The one place the app builds a network image.
//
// Every image that is not on disk yet — a cover while browsing a source, a
// chapter image that was not downloaded, an icon in the Available list —
// is fetched through the guarded image caches
// (`core/network/guarded_image_cache.dart`), never through
// `CachedNetworkImage`'s default cache, which bypassed the SSRF guard. A
// test fails if `CachedNetworkImage`, `Image.network` or `NetworkImage`
// appears anywhere else in `lib/`.

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/network/guarded_image_cache.dart';
import '../features/plugin_repos/data/plugin_icon_image_cache.dart';

class GuardedNetworkImage extends ConsumerWidget {
  /// A cover or a chapter image: a URL that came from plugin code.
  const GuardedNetworkImage({
    super.key,
    required this.url,
    this.width,
    this.height,
    this.fit,
    this.memCacheWidth,
    this.placeholder,
    this.errorWidget,
  }) : _pluginIcon = false;

  /// A plugin's icon: a URL from a repository manifest the user added, so
  /// that repository's host may be on their own network.
  const GuardedNetworkImage.pluginIcon({
    super.key,
    required this.url,
    this.width,
    this.height,
    this.fit,
    this.memCacheWidth,
    this.placeholder,
    this.errorWidget,
  }) : _pluginIcon = true;

  final String url;
  final double? width;
  final double? height;
  final BoxFit? fit;

  /// Decode width cap. Always set one for remote images: a decoded bitmap
  /// is 4 bytes per pixel however small the file is.
  final int? memCacheWidth;
  final PlaceholderWidgetBuilder? placeholder;
  final LoadingErrorWidgetBuilder? errorWidget;
  final bool _pluginIcon;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cache = ref.watch(
      _pluginIcon ? pluginIconImageCacheProvider : contentImageCacheProvider,
    );
    return CachedNetworkImage(
      imageUrl: url,
      cacheManager: cache,
      width: width,
      height: height,
      fit: fit,
      memCacheWidth: memCacheWidth,
      placeholder: placeholder,
      errorWidget: errorWidget,
    );
  }
}
