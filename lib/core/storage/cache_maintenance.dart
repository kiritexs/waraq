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
import 'package:flutter/painting.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

import '../utils/logger.dart';

/// What a clear actually managed to do. Reported so the UI can say
/// "cookies cleared" rather than claiming success it can't vouch for.
typedef ClearOutcome = ({bool ok, String? error});

const ClearOutcome _success = (ok: true, error: null);

class CacheMaintenance {
  /// [imageCaches] is every network image cache to empty — named by the
  /// caller rather than defaulted, so a new cache cannot be left out of
  /// "Clear image cache" without someone choosing to.
  CacheMaintenance({
    required CookieJar cookieJar,
    required List<BaseCacheManager> imageCaches,
  }) : _cookieJar = cookieJar,
       _imageCaches = imageCaches;

  final CookieJar _cookieJar;
  final List<BaseCacheManager> _imageCaches;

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

  /// Empties the network image caches (covers, chapter images, plugin
  /// icons).
  ///
  /// Only the CACHE — covers deliberately saved for library novels are
  /// separate files and are left alone, because losing them would make
  /// the library blank until every one was re-fetched.
  ///
  /// Empties BOTH halves. `emptyCache()` clears the files on disk, but
  /// Flutter keeps decoded images in RAM as well, so on its own the
  /// clear is invisible until the app restarts — the very images the
  /// user wanted rid of keep painting from memory. Dropping the
  /// in-memory cache costs only a re-decode.
  ///
  /// Each cache is emptied on its own: one that fails does not keep the
  /// others full, and the outcome still says it failed.
  Future<ClearOutcome> clearImageCache() async {
    final errors = <String>[];
    for (final cache in _imageCaches) {
      try {
        await cache.emptyCache();
      } catch (e) {
        log.w('[cache] image cache clear failed: $e');
        errors.add('$e');
      }
    }
    // The in-memory half is independent of the disk half, so a disk
    // failure must not leave stale bitmaps painting.
    _evictDecodedImages();
    return errors.isEmpty ? _success : (ok: false, error: errors.join('; '));
  }

  /// Everything the app can drop and simply rebuild, in one action.
  ///
  /// Deliberately NOT cookies or WebView data: both sign the user out of
  /// every source, which is a cost they should opt into per the confirm
  /// dialogs those have. Also not downloads, the library, reading
  /// history, saved covers or plugin icons — none of those regenerate on
  /// their own, so none of them are cache. What is left re-fetches
  /// silently, which is why this needs no confirmation.
  ///
  /// Today that is exactly the image cache; it stays a separate method
  /// because the guarantee it makes is about the CATEGORY, and any cache
  /// added later belongs here rather than in a new button.
  Future<ClearOutcome> clearRegenerableCaches() => clearImageCache();

  void _evictDecodedImages() {
    try {
      PaintingBinding.instance.imageCache
        ..clear()
        // `clear()` leaves images that are currently on screen; without
        // this a visible cover survives the clear.
        ..clearLiveImages();
    } catch (e) {
      log.w('[cache] in-memory image evict failed: $e');
    }
  }

  static bool get _webViewSupported =>
      defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS;
}
