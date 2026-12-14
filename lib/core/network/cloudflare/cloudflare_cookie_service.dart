// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Applies + verifies a manually-provided Cloudflare clearance.
//
// Desktop (and the universal v1 fallback on every platform): the user
// solves the challenge in their own browser, copies the `cf_clearance`
// cookie value + their browser's User-Agent from DevTools, and pastes
// them. This service writes the cookie into the shared persistent
// `cookie_jar`, pins the UA via `CloudflareStore`, and re-fetches the
// URL to confirm the clearance actually works.
//
// (Mobile slice 2 will add a hidden-WebView solve that calls
// `applyClearance` with the values it extracts automatically — same
// persistence path, no manual paste.)

import 'package:cookie_jar/cookie_jar.dart';
import 'package:dio/dio.dart';

import '../../utils/logger.dart';
import '../user_agent.dart';
import 'cloudflare_detector.dart';
import 'cloudflare_store.dart';
import '../guarded_fetch.dart';

/// Outcome of a verification fetch after applying a clearance.
enum CloudflareTestResult {
  /// Real content came back — the clearance works.
  success,

  /// Still a challenge — wrong cookie / UA, or it already expired.
  stillChallenged,

  /// Network failure (offline, host down) — inconclusive.
  networkError,
}

class CloudflareCookieService {
  CloudflareCookieService({required Dio dio, required CookieJar cookieJar})
    : _dio = dio,
      _cookieJar = cookieJar;

  final Dio _dio;
  final CookieJar _cookieJar;

  /// Writes the `cf_clearance` cookie for [url]'s host into the jar and
  /// pins [userAgent] for that host. Both are required and bound
  /// together — CF ties the cookie to the UA that earned it.
  Future<void> applyClearance({
    required Uri url,
    required String cfClearance,
    required String userAgent,
  }) async {
    final host = url.host;
    final isHttps = url.scheme == 'https';
    // Strip surrounding quotes + whitespace: users paste these from
    // DevTools / code / chat and often grab the wrapping quotes too, which
    // would break the cookie value and the UA<->cf_clearance match.
    final cookie = Cookie('cf_clearance', stripSurroundingQuotes(cfClearance))
      // Deliberately DON'T set `..domain` — a domain attribute makes
      // cookie_jar store this as a suffix-matching domain cookie that
      // leaks to EVERY subdomain (api./cdn./user-content.<host>). Real
      // cf_clearance is host-only; omitting domain keeps it exact-host.
      ..path = '/'
      // Mark secure on https so the bot-bypass token isn't replayed over
      // cleartext HTTP (where an on-path attacker could lift it). A rare
      // http-only source solved over http still gets secure=false so it
      // continues to work.
      ..secure = isHttps
      ..httpOnly = false;
    // Save scoped to the host root so the CookieManager attaches it to
    // every path under that host.
    final base = Uri(scheme: url.scheme, host: host, path: '/');
    await _cookieJar.saveFromResponse(base, [cookie]);
    await CloudflareStore.instance.save(
      host,
      stripSurroundingQuotes(userAgent),
    );
    log.i('[cloudflare] applied clearance for $host');
  }

  /// Imports a whole batch of cookies captured from an in-app WebView
  /// sign-in into the shared jar for [url]'s host. Generic counterpart to
  /// [applyClearance] — used by the global "Open in WebView / sign in" flow
  /// for ANY source (login sessions, not just Cloudflare). Returns how many
  /// cookies were written.
  ///
  /// - REPLACES the host's cookies rather than adding to them: the jar
  ///   sends exact-host cookies before domain ones and never drops a
  ///   duplicate name, so an import left on top of older cookies sent
  ///   `name=old; name=new` from then on — the stale value usually wins.
  /// - Skips a cookie Dart refuses (spaces, quotes, commas, non-ASCII are
  ///   fine in a browser, not in `dart:io`'s Cookie) instead of failing
  ///   the whole import on it.
  /// - Pins [userAgent] only with a Cloudflare clearance: a pin overrides
  ///   the User-Agent the plugin itself sends, so a plain login import
  ///   pinned the browser's Chrome UA onto a source that needs its own —
  ///   and it was challenged on every request after.
  Future<int> importCookies({
    required Uri url,
    required List<({String name, String value})> cookies,
    String? userAgent,
  }) async {
    if (cookies.isEmpty) return 0;
    final isHttps = url.scheme == 'https';
    final jarCookies = <Cookie>[];
    for (final c in cookies) {
      if (c.name.isEmpty) continue;
      try {
        jarCookies.add(
          Cookie(c.name, c.value)
            ..path = '/'
            ..secure = isHttps
            ..httpOnly = false,
        );
      } catch (e) {
        log.w('[session] skipped cookie ${c.name} for ${url.host}: $e');
      }
    }
    if (jarCookies.isEmpty) return 0;
    final base = Uri(scheme: url.scheme, host: url.host, path: '/');
    // The browser's cookies replace the jar's — except a Cloudflare pass the
    // browser doesn't have (one pasted by hand): wiping it would leave the
    // pinned User-Agent without its pass and every request challenged.
    if (!jarCookies.any((c) => c.name == 'cf_clearance')) {
      final kept = (await _cookieJar.loadForRequest(
        base,
      )).where((c) => c.name == 'cf_clearance' && c.value.isNotEmpty);
      for (final c in kept.take(1)) {
        jarCookies.add(
          Cookie(c.name, c.value)
            ..path = '/'
            ..secure = c.secure
            ..httpOnly = c.httpOnly
            ..expires = c.expires,
        );
      }
    }
    await _cookieJar.delete(base, true);
    await _cookieJar.saveFromResponse(base, jarCookies);
    final ua = userAgent == null ? '' : stripSurroundingQuotes(userAgent);
    final hasClearance = jarCookies.any(
      (c) => c.name == 'cf_clearance' && c.value.isNotEmpty,
    );
    if (ua.isNotEmpty && hasClearance) {
      await CloudflareStore.instance.save(url.host, ua);
    }
    log.i('[session] imported ${jarCookies.length} cookies for ${url.host}');
    return jarCookies.length;
  }

  /// Drops [url]'s host's pinned User-Agent — after the app was refused
  /// with the clearance it belongs to. Left in place it kept overriding the
  /// plugin's own User-Agent for nothing.
  Future<void> forgetPin(Uri url) => CloudflareStore.instance.forget(url.host);

  /// Re-fetches [url] and reports whether the clearance took. Used by
  /// the solve sheet's "Test connection" button. Goes through the same
  /// shared Dio, so the just-applied cookie + pinned UA are exercised
  /// exactly as a real plugin request would exercise them.
  Future<CloudflareTestResult> testConnection(Uri url) async {
    try {
      // Guarded like any other plugin-influenced URL: this comes from a
      // plugin's declared `baseUrl`, so a hostile or broken plugin could
      // otherwise get the app to hit loopback the moment the user taps
      // "Test connection".
      final response = await guardedFetch<String>(
        _dio,
        url.toString(),
        options: Options(
          // Accept any status so a challenge 403/503 returns a Response
          // we can inspect rather than throwing.
          validateStatus: (s) => s != null && s < 600,
          responseType: ResponseType.plain,
        ),
      );
      final challenged = isCloudflareChallenge(
        statusCode: response.statusCode,
        headers: response.headers.map,
        body: response.data,
      );
      return challenged
          ? CloudflareTestResult.stillChallenged
          : CloudflareTestResult.success;
    } on DioException catch (e) {
      // A CloudflareException wrapped by the interceptor also means
      // "still challenged".
      if (e.error.toString().contains('__CLOUDFLARE_CHALLENGE__')) {
        return CloudflareTestResult.stillChallenged;
      }
      return CloudflareTestResult.networkError;
    } catch (_) {
      return CloudflareTestResult.networkError;
    }
  }

  /// Clears a host's clearance (expired / user wants to re-solve):
  /// forgets the pinned UA and deletes the host's cookies.
  Future<void> clear(Uri url) async {
    await CloudflareStore.instance.forget(url.host);
    try {
      await _cookieJar.delete(
        Uri(scheme: url.scheme, host: url.host, path: '/'),
      );
    } catch (_) {
      // Non-persistent jar / already gone — the UA un-pin is what
      // matters for re-challenging.
    }
  }
}
