// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Reads the cookies an in-app browser holds for a site.
//
// On Windows the plugin's `CookieManager` reads through a SEPARATE hidden
// browser of its own default environment, and that read came back empty:
// Chikari's `cf_clearance` sat in the in-app browser's own cookie store
// (checked in its profile on disk, 2026-12-14) while the Cloudflare screen
// waited for it forever, and the sign-in screen's Done saved nothing. So on
// Windows the cookies are asked of the very browser on screen, through its
// DevTools protocol (`Network.getCookies` — what F12 shows, HttpOnly ones
// included). Everywhere else, and if that call fails, `CookieManager`.

import 'package:flutter/foundation.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

import '../../../core/utils/logger.dart';
import '../data/web_view_profile.dart';

/// The cookies [controller]'s browser would send to [url].
Future<List<({String name, String value})>> readSiteCookies(
  InAppWebViewController? controller,
  Uri url,
) async {
  if (!kIsWeb &&
      defaultTargetPlatform == TargetPlatform.windows &&
      controller != null) {
    try {
      // The cookies this page would send; then, if Cloudflare's is not
      // among them, every cookie of the profile filtered to the site —
      // `cf_clearance` is a PARTITIONED cookie (keyed to the site that
      // set it), the kind flutter_inappwebview 6.1.x cannot see on
      // Windows (issue #2314), and a page-scoped read may miss it too.
      final forPage = _cdpCookies(
        await controller.callDevToolsProtocolMethod(
          methodName: 'Network.getCookies',
          parameters: {
            'urls': [url.toString()],
          },
        ),
        url,
      );
      if (forPage.any((c) => c.name == 'cf_clearance')) return forPage;
      final all = _cdpCookies(
        await controller.callDevToolsProtocolMethod(
          methodName: 'Network.getAllCookies',
        ),
        url,
      );
      var merged = [
        ...forPage,
        for (final c in all)
          if (!forPage.any((p) => p.name == c.name)) c,
      ];
      if (!merged.any((c) => c.name == 'cf_clearance')) {
        // The browser-wide store, partitioned cookies included.
        try {
          final stored = _cdpCookies(
            await controller.callDevToolsProtocolMethod(
              methodName: 'Storage.getCookies',
            ),
            url,
          );
          merged = [
            ...merged,
            for (final c in stored)
              if (!merged.any((p) => p.name == c.name)) c,
          ];
        } catch (e) {
          log.w('[webview] Storage.getCookies: $e');
        }
      }
      return merged;
    } catch (e) {
      log.w('[webview] DevTools cookie read failed, falling back: $e');
    }
  }
  final cookies = await CookieManager.instance(
    webViewEnvironment: await webViewEnvironment(),
  ).getCookies(url: WebUri(url.toString()));
  return [
    for (final c in cookies) (name: c.name, value: c.value?.toString() ?? ''),
  ];
}

/// Deletes [name] from the in-app browser's store for [url]'s site, so the
/// site has to hand out a fresh one (a rejected `cf_clearance`).
///
/// Windows: through the on-screen browser's DevTools, for the host and
/// its parent domain, with the site's partition key too — Cloudflare's
/// clearance is a partitioned cookie there. Elsewhere `CookieManager`.
/// Best effort: a cookie that survives just means the next solve sees
/// the same value and says the site refuses the app.
Future<void> deleteSiteCookie(
  InAppWebViewController? controller,
  Uri url,
  String name,
) async {
  final host = url.host.toLowerCase();
  final domains = <String>{host, '.$host'};
  final parts = host.split('.');
  if (parts.length > 2) {
    final parent = parts.sublist(1).join('.');
    domains.addAll({parent, '.$parent'});
  }
  if (!kIsWeb &&
      defaultTargetPlatform == TargetPlatform.windows &&
      controller != null) {
    final site =
        '${url.scheme}://${parts.length > 2 ? parts.sublist(parts.length - 2).join('.') : host}';
    for (final domain in domains) {
      for (final partitioned in [true, false]) {
        try {
          await controller.callDevToolsProtocolMethod(
            methodName: 'Network.deleteCookies',
            parameters: {
              'name': name,
              'domain': domain,
              if (partitioned)
                'partitionKey': {
                  'topLevelSite': site,
                  'hasCrossSiteAncestor': false,
                },
            },
          );
        } catch (e) {
          // An older engine without partition keys refuses that form;
          // the plain one still runs.
          log.w('[webview] DevTools cookie delete ($domain): $e');
        }
      }
    }
    return;
  }
  for (final domain in domains) {
    try {
      await CookieManager.instance(
        webViewEnvironment: await webViewEnvironment(),
      ).deleteCookie(url: WebUri(url.toString()), name: name, domain: domain);
    } catch (e) {
      log.w('[webview] cookie delete ($domain): $e');
    }
  }
}

/// The cookies in a DevTools `cookies` answer that belong to [url]'s
/// host: its own, or its parent domain's (`.example.com`).
List<({String name, String value})> _cdpCookies(Object? result, Uri url) {
  final list = result is Map ? result['cookies'] : null;
  if (list is! List) return const [];
  final host = url.host.toLowerCase();
  return [
    for (final c in list)
      if (c is Map &&
          c['name'] is String &&
          cookieDomainMatches(host, '${c['domain'] ?? ''}'))
        (name: c['name'] as String, value: '${c['value'] ?? ''}'),
  ];
}

/// Whether a cookie set for [domain] (`example.com` or `.example.com`) is
/// sent to [host] — the same host, or a subdomain of it.
bool cookieDomainMatches(String host, String domain) {
  final d = domain.toLowerCase().replaceFirst(RegExp(r'^\.'), '');
  if (d.isEmpty) return false;
  final h = host.toLowerCase();
  return h == d || h.endsWith('.$d');
}
