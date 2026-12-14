// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Network images go through the same guarded connection as plugin requests.
//
// THE HOLE THIS CLOSES
// --------------------
// Covers, chapter images and plugin icons that are not on disk yet are shown
// with `CachedNetworkImage`. Its default cache downloads through its own
// HTTP client, which never ran the SSRF guard: no URL check, no DNS check,
// no vetted connection. A plugin that named `http://192.168.1.1/...` as a
// cover made the app send that request into the user's network the moment
// the cover was shown. Nothing came back to the plugin — the bytes only
// reach the image decoder — but a GET is enough to poke many LAN devices.
//
// So the image cache's download step (`FileService`) is replaced by one that
// fetches with `guardedFetch` on the shared Dio: the URL and scheme check,
// the DNS check on every redirect hop, the connection pinned to the checked
// address (`vetted_connection.dart`), and the response size cap. Images also
// get the shared Dio's cookies, User-Agent and Cloudflare handling, the same
// as the pages they appear on.
//
// TWO CACHES, ONE PER TRUST LEVEL
// -------------------------------
//   * content (here): covers and chapter images. Their URLs come from plugin
//     code, so no host is trusted.
//   * plugin icons (`plugin_repos/data/plugin_icon_image_cache.dart`): their
//     URLs come from repository manifests the user added, so the hosts of
//     those repositories are trusted, exactly as the icon download at
//     install time already does. A repository served from the user's own PC
//     keeps its icons.
//
// `GuardedNetworkImage` (lib/widgets) is the only place a network image is
// built, so no screen can reach the network around this.

import 'package:dio/dio.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import 'guarded_fetch.dart';
import 'network_providers.dart';

/// Downloads for an image cache through [guardedFetch] on the shared Dio.
class GuardedImageFileService extends FileService {
  GuardedImageFileService(this._dio, {Set<String> Function()? trustedHosts})
    : _trustedHosts = trustedHosts ?? _noTrustedHosts;

  static Set<String> _noTrustedHosts() => const {};

  final Future<Dio> Function() _dio;

  /// Hosts exempt from the private-address rule, read per request so a
  /// repository added a moment ago counts at once.
  final Set<String> Function() _trustedHosts;

  @override
  Future<FileServiceResponse> get(
    String url, {
    Map<String, String>? headers,
  }) async {
    final response = await guardedFetch<List<int>>(
      await _dio(),
      url,
      trustedHosts: _trustedHosts(),
      options: Options(
        responseType: ResponseType.bytes,
        // The cache sends If-None-Match when it revalidates; keep it.
        headers: headers,
        // Every status goes back to the cache, which decides what it means:
        // 200 stores, 304 keeps the copy it has, anything else fails the
        // load. Throwing here would turn a 304 into a broken image.
        validateStatus: (s) => s != null && s < 600,
      ),
    );
    final bytes = response.data ?? const <int>[];
    // The package's own response type, so how long an image is kept, its
    // ETag and its file extension are worked out exactly as before.
    return HttpGetResponse(
      http.StreamedResponse(
        Stream.value(bytes),
        // No status at all means an interceptor answered (the debug
        // fixture host); Dio treats that as success, so does this.
        response.statusCode ?? 200,
        contentLength: bytes.length,
        headers: {
          for (final entry in response.headers.map.entries)
            entry.key.toLowerCase(): entry.value.join(', '),
        },
      ),
      response.realUri,
    );
  }
}

/// Cache key of [contentImageCacheProvider] — also its folder name.
const String kContentImageCacheKey = 'waraqContentImages';

/// The download step of [contentImageCacheProvider]. Its own provider so a
/// test can exercise it against a fake Dio without a cache folder.
final contentImageFileServiceProvider = Provider<GuardedImageFileService>(
  (ref) => GuardedImageFileService(() => ref.read(dioProvider.future)),
);

/// The cache for covers and chapter images: plugin-supplied URLs, nothing
/// trusted. One instance for the app's lifetime — the package expects a
/// single manager per key.
final contentImageCacheProvider = Provider<BaseCacheManager>(
  (ref) => CacheManager(
    Config(
      kContentImageCacheKey,
      fileService: ref.watch(contentImageFileServiceProvider),
    ),
  ),
);
