// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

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

import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

import '../../../core/network/public_suffix.dart';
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
  final domains = cookieDomainsFor(host);
  if (!kIsWeb &&
      defaultTargetPlatform == TargetPlatform.windows &&
      controller != null) {
    final site = '${url.scheme}://${registrableDomainOf(host)}';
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
List<({String name, String value})> _cdpCookies(Object? result, Uri url) =>
    cdpCookiesFor(result, url);

/// The cookies in a DevTools cookie list that [url]'s site would get: the
/// domain must match, a partitioned cookie must belong to this site (not
/// one partitioned under another site that embedded it), and of several
/// with the same name the one that expires last wins.
@visibleForTesting
List<({String name, String value})> cdpCookiesFor(Object? result, Uri url) {
  final list = result is Map ? result['cookies'] : null;
  if (list is! List) return const [];
  final host = url.host.toLowerCase();
  final site = registrableDomainOf(host);
  final best = <String, ({String value, num expires})>{};
  for (final c in list) {
    if (c is! Map || c['name'] is! String) continue;
    if (!cookieDomainMatches(host, '${c['domain'] ?? ''}')) continue;
    final key = c['partitionKey'];
    final topLevel = key is Map ? key['topLevelSite'] : key;
    if (topLevel is String && topLevel.isNotEmpty) {
      final topHost = Uri.tryParse(topLevel)?.host ?? topLevel;
      if (registrableDomainOf(topHost) != site) continue;
    }
    final name = c['name'] as String;
    final expires = c['expires'] is num ? c['expires'] as num : -1;
    final seen = best[name];
    // -1 is a session cookie: it lives until the browser closes.
    final rank = expires < 0 ? double.infinity : expires;
    final seenRank = seen == null
        ? null
        : (seen.expires < 0 ? double.infinity : seen.expires);
    if (seenRank == null || rank > seenRank) {
      best[name] = (value: '${c['value'] ?? ''}', expires: expires);
    }
  }
  return [for (final e in best.entries) (name: e.key, value: e.value.value)];
}

/// Whether a cookie set for [domain] (`example.com` or `.example.com`) is
/// sent to [host] — the same host, or a subdomain of it.
bool cookieDomainMatches(String host, String domain) {
  final d = domain.toLowerCase().replaceFirst(RegExp(r'^\.'), '');
  if (d.isEmpty) return false;
  final h = host.toLowerCase();
  return h == d || h.endsWith('.$d');
}

/// [host]'s registrable domain — `example.co.uk` for `a.example.co.uk`,
/// from the Public Suffix List (the last two labels are wrong for `co.uk`
/// and the like). An IP address or a bare suffix comes back unchanged.
@visibleForTesting
String registrableDomainOf(String host) {
  final h = host.toLowerCase();
  if (InternetAddress.tryParse(h) != null) return h;
  final suffix = PublicSuffixList.bundled.publicSuffixOf(h);
  if (suffix.isEmpty || suffix == h) return h;
  final rest = h.substring(0, h.length - suffix.length - 1).split('.');
  return '${rest.last}.$suffix';
}

/// Every domain a cookie for [host] can be stored under: the host and each
/// parent up to its registrable domain, with and without a leading dot.
@visibleForTesting
Set<String> cookieDomainsFor(String host) {
  final h = host.toLowerCase();
  final top = registrableDomainOf(h);
  final out = <String>{};
  var d = h;
  while (true) {
    out.addAll({d, '.$d'});
    if (d == top || !d.contains('.')) break;
    d = d.substring(d.indexOf('.') + 1);
  }
  return out;
}
