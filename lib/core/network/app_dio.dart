// Single shared Dio instance for all plugin HTTP traffic. See
// ARCHITECTURE.md §15.1 — one global Dio + shared cookie_jar means
// Cloudflare cookies (which are domain-scoped) benefit every plugin
// scraping the same host.
//
// Per-plugin headers (User-Agent, custom auth) are applied later by the
// plugin engine when it calls `Dio.get(..., options: Options(extra: {
// 'pluginId': X, 'userAgent': Y, 'headers': {...} }))`. Phase 2.0 keeps
// the surface minimal — interceptor logic per plugin lands with the JS
// bridge in Phase 2.2.

import 'dart:io';

import 'package:cookie_jar/cookie_jar.dart';
import 'package:dio/dio.dart';
import 'package:dio_cookie_manager/dio_cookie_manager.dart';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../utils/logger.dart';
import 'test_fixture_interceptor.dart';

/// Default User-Agent. Plugins may override per-request via
/// `Options.extra['userAgent']` once the bridge is wired (Phase 2.2).
const String defaultUserAgent =
    'Novel/0.0.1 (+https://github.com/kiritexs/novel)';

/// Builds the persistent cookie jar. Cookies live under
/// `<appDocs>/cookies/` so they survive app restarts (Cloudflare
/// `cf_clearance` cookies in particular are valuable to keep).
Future<CookieJar> buildCookieJar() async {
  final dir = await getApplicationDocumentsDirectory();
  final cookieDir = Directory(p.join(dir.path, 'cookies'));
  if (!cookieDir.existsSync()) {
    cookieDir.createSync(recursive: true);
  }
  return PersistCookieJar(
    storage: FileStorage(cookieDir.path),
    ignoreExpires: false,
  );
}

/// Builds the shared Dio instance. Pass an existing `cookieJar` to share
/// cookie state across instances (e.g. tests using an in-memory jar).
Dio buildAppDio({required CookieJar cookieJar}) {
  final dio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 30),
      sendTimeout: const Duration(seconds: 15),
      headers: {
        'User-Agent': defaultUserAgent,
        'Accept': '*/*',
        'Accept-Language': 'en,*;q=0.5',
      },
      followRedirects: true,
      maxRedirects: 5,
    ),
  );

  // Order matters: cookies first so logging sees cookie-bearing requests.
  dio.interceptors
    ..add(CookieManager(cookieJar))
    ..add(_LoggingInterceptor());

  // Debug-only: serve bundled fixture HTML to the test plugin's fake
  // host so the dev-install button produces visible novel cards instead
  // of connection errors. Inserted at index 0 so it short-circuits
  // before the real network ever sees the request.
  if (kDebugMode) {
    dio.interceptors.insert(0, TestFixtureInterceptor());
  }

  return dio;
}

class _LoggingInterceptor extends Interceptor {
  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    final pluginId = options.extra['pluginId'] as String?;
    final tag = pluginId == null ? '[net]' : '[net:$pluginId]';
    log.d('$tag → ${options.method} ${options.uri}');
    handler.next(options);
  }

  @override
  void onResponse(
    Response<dynamic> response,
    ResponseInterceptorHandler handler,
  ) {
    final pluginId = response.requestOptions.extra['pluginId'] as String?;
    final tag = pluginId == null ? '[net]' : '[net:$pluginId]';
    log.d('$tag ← ${response.statusCode} ${response.requestOptions.uri}');
    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    final pluginId = err.requestOptions.extra['pluginId'] as String?;
    final tag = pluginId == null ? '[net]' : '[net:$pluginId]';
    log.w('$tag ✗ ${err.requestOptions.uri}  ${err.type}  ${err.message}');
    handler.next(err);
  }
}
