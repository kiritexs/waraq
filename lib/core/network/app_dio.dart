// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Single shared Dio instance for all plugin HTTP traffic.
// One global Dio + shared cookie_jar means Cloudflare cookies (which are
// domain-scoped) benefit every plugin scraping the same host.
//
// Per-plugin headers (User-Agent, custom auth) are applied later by the
// plugin engine when it calls `Dio.get(..., options: Options(extra: {
// 'pluginId': X, 'userAgent': Y, 'headers': {...} }))`. Phase 2.0 keeps
// the surface minimal — interceptor logic per plugin lands with the JS
// bridge in Phase 2.2.

import 'dart:io';

import 'package:cookie_jar/cookie_jar.dart';
import 'package:dio/dio.dart';
import 'package:dio/io.dart';
import 'package:dio_cookie_manager/dio_cookie_manager.dart';
import 'package:flutter/foundation.dart' show kDebugMode;

import '../utils/logger.dart';
import '../storage/app_internal_storage.dart';
import 'cloudflare/cloudflare_interceptor.dart';
import 'domain_checked_cookie_jar.dart';
import 'retry_status.dart';
import 'test_fixture_interceptor.dart';
import 'url_guard.dart';
import 'user_agent.dart';
import 'vetted_connection.dart';

// `defaultUserAgent` + the live `UserAgentStore` / `UserAgentInterceptor`
// now live in `user_agent.dart` (the UA is user-configurable via
// Settings → Advanced; the store keeps the running Dio in sync).

/// Builds the persistent cookie jar. Cookies live in the app's private
/// folder (`app_internal_storage.dart`) so they survive app restarts —
/// Cloudflare `cf_clearance` cookies in particular are valuable to keep —
/// and, being session credentials, never in a folder that syncs.
Future<CookieJar> buildCookieJar() async {
  final cookieDir = await appInternalDirectory('cookies');
  // Wrapped so a response can only set cookies for its own site — see
  // `domain_checked_cookie_jar.dart`. `cookie_jar` itself never checks.
  return DomainCheckedCookieJar(
    PersistCookieJar(
      storage: FileStorage(cookieDir.path),
      ignoreExpires: false,
    ),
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
      // No `User-Agent` here. Dio merges these headers into every request
      // BEFORE interceptors run, so one set here reached
      // UserAgentInterceptor looking exactly like a UA a plugin had chosen,
      // and the user's UA setting was never applied. The interceptor sets
      // it, from that setting, whenever a request does not name its own.
      headers: {
        'Accept': '*/*',
        // Neutral — don't bias content negotiation toward English. An
        // Arabic-first source serves Arabic by default; a hardcoded
        // `en,*` made some sites return English titles/dates.
        'Accept-Language': '*',
      },
      followRedirects: true,
      maxRedirects: 5,
    ),
  );

  // Cap concurrent sockets PER HOST.
  //
  // dart:io's default is unlimited, which was fine while downloads were
  // one chapter per source. They are not: three chapters can now drain
  // at once and each fetches its images four-wide, so one site could see
  // fifteen simultaneous connections from a phone. That is not a
  // throughput win — it is what a rate limiter and a Cloudflare rule are
  // built to notice, and the resulting block is per host and lands on
  // the cookie jar, so it takes ordinary browsing down with the
  // download.
  //
  // Six is what browsers have settled on for the same trade-off.
  //
  // The connection factory makes a guarded (plugin) fetch connect to the
  // address its SSRF check approved, closing DNS rebinding; every other
  // request connects exactly as dart:io would. See vetted_connection.dart.
  dio.httpClientAdapter = IOHttpClientAdapter(
    createHttpClient: () => HttpClient()
      ..maxConnectionsPerHost = 6
      ..connectionFactory = vettedConnectionFactory(),
  );

  // Order matters: cookies first so logging sees cookie-bearing
  // requests. UserAgentInterceptor next — it stamps the user-configurable
  // default UA onto every request. CloudflareInterceptor sits right after
  // so, on request, its per-host solved-UA pin OVERRIDES that default (the
  // cf_clearance cookie is bound to the solving UA); on response it
  // converts a challenge into a typed CloudflareException before the body
  // reaches the plugin. The retry interceptor is last so it sees the final
  // error after logging (and correctly ignores the CF challenge).
  dio.interceptors
    ..add(TolerantCookieManager(cookieJar))
    ..add(UserAgentInterceptor())
    ..add(CloudflareInterceptor())
    ..add(_ResponseSizeInterceptor())
    ..add(_LoggingInterceptor())
    ..add(_RetryInterceptor(dio));

  // Debug-only: serve bundled fixture HTML to the test plugin's fake
  // host so the dev-install button produces visible novel cards instead
  // of connection errors. Inserted at index 0 so it short-circuits
  // before the real network ever sees the request.
  if (kDebugMode) {
    dio.interceptors.insert(0, TestFixtureInterceptor());
  }

  return dio;
}

/// Rejects responses whose body exceeds [kMaxPluginResponseBytes] so a
/// hostile / runaway endpoint can't push an unbounded body downstream
/// (where it would be re-encoded into the JS runtime). Best-effort: Dio
/// has already buffered the body by `onResponse`, but rejecting here
/// stops it propagating to the plugin / JSON encode.
class _ResponseSizeInterceptor extends Interceptor {
  @override
  void onResponse(
    Response<dynamic> response,
    ResponseInterceptorHandler handler,
  ) {
    final data = response.data;
    final len = data is String ? data.length : (data is List ? data.length : 0);
    if (len > kMaxPluginResponseBytes) {
      handler.reject(
        DioException(
          requestOptions: response.requestOptions,
          message: 'Response too large ($len bytes > $kMaxPluginResponseBytes)',
        ),
      );
      return;
    }
    handler.next(response);
  }
}

/// Retries a transient network failure (connection error / timeout) ONCE,
/// after a short delay, and ONLY for idempotent (GET/HEAD) requests. These
/// are usually recoverable — a stale keep-alive socket, a momentary drop,
/// or (common on Windows) the network stack not being ready for the very
/// first request right after the app launches, which surfaces as a
/// `connectionError` ("socket is not connected"). One retry turns that
/// into a success instead of an error, without delaying or spamming when
/// the connection is genuinely down (that surfaces immediately after the
/// single retry). Best-practice scope: idempotent methods + transient
/// types only — never a POST (could double-submit) and never a 4xx/5xx.
class _RetryInterceptor extends Interceptor {
  _RetryInterceptor(this._dio);

  final Dio _dio;

  // One quick retry only — recovers a genuine single-blip transient (e.g.
  // the network stack not being ready for the first request after launch)
  // without spamming the log or noticeably delaying the error when the
  // connection is really down.
  static const int _maxRetries = 1;
  static const Duration _baseDelay = Duration(milliseconds: 300);

  static bool _isTransient(DioException err) {
    switch (err.type) {
      case DioExceptionType.connectionError:
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        return true;
      case DioExceptionType.unknown:
        // Some platforms wrap a transient socket failure as `unknown`.
        return err.error is SocketException;
      default:
        return false; // 4xx/5xx, cancellations, bad-cert → don't retry
    }
  }

  /// Only idempotent methods are safe to auto-retry — re-sending a POST
  /// could double-submit (a login, a search form). All our scraping is
  /// GET, so this is the common case anyway.
  static bool _isIdempotent(String method) {
    final m = method.toUpperCase();
    return m == 'GET' || m == 'HEAD';
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final attempt = (err.requestOptions.extra['__retry'] as int?) ?? 0;
    if (!_isIdempotent(err.requestOptions.method) ||
        !_isTransient(err) ||
        attempt >= _maxRetries) {
      handler.next(err);
      return;
    }
    // Signal the UI we're inside a retry window — covers the backoff
    // delay AND the second attempt's network time so users see a clear
    // "Retrying…" caption under any spinner rather than an unexplained
    // stuck-looking indicator. Always paired with end() in the finally.
    NetworkRetryStatus.instance.begin();
    try {
      await Future<void>.delayed(_baseDelay);
      final options = err.requestOptions
        ..extra = {...err.requestOptions.extra, '__retry': attempt + 1};
      try {
        handler.resolve(await _dio.fetch<dynamic>(options));
      } catch (e, st) {
        // Catch every error type (not just DioException). On Windows the
        // retried fetch can surface as a bare SocketException through an
        // interceptor-chain edge case; a bare `on DioException catch` would
        // miss it and the throw would escape onError, leaving Dio's
        // interceptor queue dangling — observed in the wild as the
        // `[ERROR:flutter/runtime/dart_isolate.cc] Unhandled exception:
        // SocketException: ...` that hit the user on a blocked-connection
        // test. Wrapping any non-DioException as a DioException keeps the
        // handler chain consistent and ensures the awaiting caller (host
        // bridge in plugin_worker) always sees a typed Dio rejection it
        // can format into the connection-error message.
        final wrapped = e is DioException
            ? e
            : DioException(
                requestOptions: err.requestOptions,
                error: e,
                stackTrace: st,
                type: DioExceptionType.unknown,
              );
        handler.next(wrapped);
      }
    } finally {
      NetworkRetryStatus.instance.end();
    }
  }
}

class _LoggingInterceptor extends Interceptor {
  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    final pluginId = options.extra['pluginId'] as String?;
    final tag = pluginId == null ? '[net]' : '[net:$pluginId]';
    // Distinguish retried attempts with ↻ instead of →. The retry
    // interceptor calls _dio.fetch(options), which re-enters this chain;
    // without this marker the log just shows two identical → lines per
    // failure and looks like a duplicate-fire bug.
    final isRetry = (options.extra['__retry'] as int?) != null;
    final arrow = isRetry ? '↻' : '→';
    log.d('$tag $arrow ${options.method} ${options.uri}');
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

/// dio_cookie_manager, minus the one way it fails a whole request: it
/// forgives a Set-Cookie that `dart:io` rejects with an HttpException
/// (`ignoreInvalidCookies`), but `Cookie.fromSetCookieValue` also throws
/// FormatException — raw Arabic text, JSON, a stray quote — and that one
/// escaped, turning EVERY response from such a site into a
/// CookieManagerSaveException. Here the readable cookies are kept and the
/// odd one is skipped, as a browser would.
class TolerantCookieManager extends CookieManager {
  TolerantCookieManager(super.cookieJar) : super(ignoreInvalidCookies: true);

  @override
  Future<void> saveCookies(Response<dynamic> response) async {
    try {
      await super.saveCookies(response);
    } on FormatException catch (e) {
      log.w('[cookies] skipped a malformed Set-Cookie: $e');
      final good = <Cookie>[];
      for (final raw
          in response.headers[HttpHeaders.setCookieHeader] ??
              const <String>[]) {
        try {
          good.add(Cookie.fromSetCookieValue(raw));
        } catch (_) {
          // The odd one out.
        }
      }
      if (good.isEmpty) return;
      final uri = response.requestOptions.uri.resolveUri(response.realUri);
      await cookieJar.saveFromResponse(uri, good);
    }
  }
}
