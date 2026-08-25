// Clearing the caches an app like this accumulates.
//
// WHY THIS IS A USER-FACING FEATURE, NOT JUST HOUSEKEEPING
// -------------------------------------------------------
// Everything here exists because a *source* misbehaved and the state we
// cached from it is now the problem:
//
//   * COOKIES — a stale Cloudflare clearance or an expired login makes a
//     source start failing in ways no amount of retrying fixes. Clearing
//     them is the standard first thing to try, and it's why Mihon puts
//     the same button in Advanced.
//   * WEBVIEW DATA — the in-app WebView keeps its own cookie/localStorage
//     jar, separate from Dio's. A sign-in that went wrong lives there.
//   * IMAGES — a cover that 404'd or came back corrupt is cached as such.
//
// Each operation is independent and best-effort: clearing cookies must
// still happen if the image cache can't be reached.

import 'package:cookie_jar/cookie_jar.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

import '../utils/logger.dart';

/// What a clear actually managed to do. Reported so the UI can say
/// "cookies cleared" rather than claiming success it can't vouch for.
typedef ClearOutcome = ({bool ok, String? error});

const ClearOutcome _success = (ok: true, error: null);

class CacheMaintenance {
  CacheMaintenance({required CookieJar cookieJar, BaseCacheManager? imageCache})
    : _cookieJar = cookieJar,
      _imageCache = imageCache ?? DefaultCacheManager();

  final CookieJar _cookieJar;
  final BaseCacheManager _imageCache;

  /// Forgets every cookie held for source traffic.
  ///
  /// This signs the user out of every source, which is a real cost — so
  /// the caller confirms first. It is still the right first move when a
  /// source starts returning challenge pages.
  Future<ClearOutcome> clearCookies() async {
    try {
      await _cookieJar.deleteAll();
      return _success;
    } catch (e) {
      log.w('[cache] cookie clear failed: $e');
      return (ok: false, error: '$e');
    }
  }

  /// Clears the in-app WebView's own storage.
  ///
  /// SEPARATE from [clearCookies]: the WebView keeps its own cookie jar,
  /// localStorage and caches, and a Cloudflare clearance obtained in the
  /// WebView lives there rather than in Dio's jar. Clearing one and not
  /// the other is how "I cleared cookies and it still fails" happens.
  Future<ClearOutcome> clearWebViewData() async {
    // No WebView on desktop — report success rather than a scary error
    // for something that legitimately has nothing to clear.
    if (!_webViewSupported) return _success;
    try {
      await CookieManager.instance().deleteAllCookies();
      await InAppWebViewController.clearAllCache();
      return _success;
    } catch (e) {
      log.w('[cache] webview clear failed: $e');
      return (ok: false, error: '$e');
    }
  }

  /// Empties the network image cache (covers and source icons).
  ///
  /// Only the CACHE — covers deliberately saved for library novels are
  /// separate files and are left alone, because losing them would make
  /// the library blank until every one was re-fetched.
  Future<ClearOutcome> clearImageCache() async {
    try {
      await _imageCache.emptyCache();
      return _success;
    } catch (e) {
      log.w('[cache] image cache clear failed: $e');
      return (ok: false, error: '$e');
    }
  }

  static bool get _webViewSupported =>
      defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS;
}
