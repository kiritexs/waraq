// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Debug-only Dio interceptor that short-circuits requests to the test
// plugin's fake host (`example-novels.test`) and serves bundled fixture
// HTML from `test/fixtures/test_plugin/`. Wired into `buildAppDio` only
// when `kDebugMode == true`, so production builds never touch this code.
//
// This is what makes the **Install test source (dev)** flow actually
// produce visible novel cards instead of `Failed host lookup` errors —
// the test plugin uses a fake URL that doesn't resolve in DNS, so without
// this interceptor every popular/latest/search/details/chapter call
// would fail with a connection error.
//
// Mirrors the pattern from `lib/spike/06_plugin_pipeline.dart`'s
// `_FixtureInterceptor`. When the spike directory is deleted in
// Phase 6.5, this becomes the canonical fixture-mocking implementation.

import 'package:dio/dio.dart';
import 'package:flutter/services.dart' show rootBundle;

/// Hostname the bundled test plugin (`test/fixtures/test_plugin/plugin.js`)
/// uses for its `baseUrl`. Real production plugins hit real domains.
const String _testHost = 'example-novels.test';

class TestFixtureInterceptor extends Interceptor {
  TestFixtureInterceptor();

  /// Cache fixture bodies after the first read — `rootBundle.loadString`
  /// is fast but each call still hits the asset bundle. Only 5 entries
  /// total, so memory cost is trivial.
  final Map<String, String> _cache = {};

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    if (options.uri.host != _testHost) {
      handler.next(options);
      return;
    }

    final fixture = _resolveFixturePath(options.uri.path);
    if (fixture == null) {
      handler.next(options);
      return;
    }

    try {
      final body = _cache[fixture] ??= await rootBundle.loadString(fixture);
      handler.resolve(
        Response<String>(
          requestOptions: options,
          statusCode: 200,
          data: body,
          headers: Headers.fromMap({
            'content-type': ['text/html; charset=utf-8'],
          }),
        ),
      );
    } catch (_) {
      // If the fixture asset is missing for any reason, fall through
      // to the real network so the failure surfaces as a normal Dio
      // error and the screen renders ErrorState. Don't silently swallow.
      handler.next(options);
    }
  }

  /// Maps URL paths from the bundled test plugin onto fixture files.
  /// More-specific patterns first — `/novel/.../chapter-1` must hit the
  /// chapter fixture before the generic novel-details one matches.
  String? _resolveFixturePath(String path) {
    if (path.contains('/chapter')) {
      return 'test/fixtures/test_plugin/chapter.html';
    }
    if (path.contains('/novel/')) {
      return 'test/fixtures/test_plugin/novel.html';
    }
    if (path.startsWith('/popular')) {
      return 'test/fixtures/test_plugin/popular.html';
    }
    if (path.startsWith('/latest')) {
      return 'test/fixtures/test_plugin/latest.html';
    }
    if (path.startsWith('/search')) {
      return 'test/fixtures/test_plugin/search.html';
    }
    return null;
  }
}
