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
  /// sign-in into the shared jar for [url]'s host, and pins [userAgent] so
  /// replayed requests look identical to the session that earned them.
  /// Generic counterpart to [applyClearance] — used by the global "Open in
  /// WebView / sign in" flow for ANY source (login sessions, not just
  /// Cloudflare). Returns how many cookies were written.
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
      jarCookies.add(
        Cookie(c.name, c.value)
          ..path = '/'
          ..secure = isHttps
          ..httpOnly = false,
      );
    }
    if (jarCookies.isEmpty) return 0;
    final base = Uri(scheme: url.scheme, host: url.host, path: '/');
    await _cookieJar.saveFromResponse(base, jarCookies);
    final ua = userAgent == null ? '' : stripSurroundingQuotes(userAgent);
    if (ua.isNotEmpty) {
      await CloudflareStore.instance.save(url.host, ua);
    }
    log.i('[session] imported ${jarCookies.length} cookies for ${url.host}');
    return jarCookies.length;
  }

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
