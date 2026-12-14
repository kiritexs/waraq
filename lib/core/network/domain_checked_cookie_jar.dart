// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Enforces the RFC 6265 rule that a response may only set cookies for its
// own site.
//
// `cookie_jar` stores a cookie under whatever `Domain=` attribute it
// carries and never checks it against the host that sent it. RFC 6265
// §5.3 step 6 is explicit: if the request host does not domain-match the
// Domain attribute, "ignore the cookie entirely". Without that, any
// response could plant cookies for an unrelated site — and in this app
// ANY plugin can make the app request ANY site, so that is a plugin
// fixing sessions on the sources the user actually reads.
//
// A decorator rather than a fork of the package: every consumer is typed
// against the abstract `CookieJar`, so wrapping the real jar changes
// nothing else.

import 'dart:io';

import 'package:cookie_jar/cookie_jar.dart';

import 'public_suffix.dart';

class DomainCheckedCookieJar implements CookieJar {
  DomainCheckedCookieJar(this._inner);

  final CookieJar _inner;

  @override
  bool get ignoreExpires => _inner.ignoreExpires;

  @override
  Future<void> saveFromResponse(Uri uri, List<Cookie> cookies) {
    final host = uri.host.toLowerCase();
    final accepted = <Cookie>[];
    for (final cookie in cookies) {
      final domain = cookie.domain;
      if (!acceptsCookieDomain(host: host, domain: domain)) continue;
      // Accepted with a public-suffix Domain means the host IS that suffix
      // (a site served at `github.io` itself). RFC 6265 §5.3 step 5: keep
      // it, but host-only — scoped as a domain cookie it would reach every
      // site under the suffix.
      if (domain != null && PublicSuffixList.bundled.isPublicSuffix(domain)) {
        cookie.domain = null;
      }
      accepted.add(cookie);
    }
    if (accepted.isEmpty) return Future.value();
    return _inner.saveFromResponse(uri, accepted);
  }

  /// Expired cookies are left out. cookie_jar's own check sends an
  /// expired cookie anyway when it is Secure and the request is https —
  /// so an expired clearance or session went out on every request.
  @override
  Future<List<Cookie>> loadForRequest(Uri uri) async {
    final now = DateTime.now();
    return [
      for (final c in await _inner.loadForRequest(uri))
        if (c.expires == null || c.expires!.isAfter(now)) c,
    ];
  }

  @override
  Future<void> deleteAll() => _inner.deleteAll();

  @override
  Future<void> delete(Uri uri, [bool withDomainSharedCookie = false]) =>
      _inner.delete(uri, withDomainSharedCookie);
}

/// Whether a response from [host] may set a cookie carrying [domain].
///
/// - No Domain attribute: a host-only cookie, already scoped to [host].
///   Always fine — and it is how the Cloudflare solve stores
///   `cf_clearance`, which must keep working.
/// - A PUBLIC SUFFIX (`com`, `co.uk`, `com.sa`, `github.io` — Mozilla's
///   Public Suffix List, see `public_suffix.dart`): a cookie scoped to it
///   would reach every site under it. Refused, unless it is exactly
///   [host] — then the jar keeps it host-only (RFC 6265 §5.3 step 5).
/// - Otherwise RFC 6265 domain-match: [host] equals the domain, or is a
///   subdomain of it — and that suffix form only for host NAMES, never
///   for an IP address, which must match exactly.
bool acceptsCookieDomain({required String host, required String? domain}) {
  if (domain == null) return true;
  var d = domain.toLowerCase().trim();
  if (d.startsWith('.')) d = d.substring(1);
  if (d.isEmpty) return false;
  if (PublicSuffixList.bundled.isPublicSuffix(d)) return host == d;
  if (host == d) return true;
  if (InternetAddress.tryParse(host) != null) return false;
  return host.endsWith('.$d');
}
