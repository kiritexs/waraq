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

class DomainCheckedCookieJar implements CookieJar {
  DomainCheckedCookieJar(this._inner);

  final CookieJar _inner;

  @override
  bool get ignoreExpires => _inner.ignoreExpires;

  @override
  Future<void> saveFromResponse(Uri uri, List<Cookie> cookies) {
    final host = uri.host.toLowerCase();
    final accepted = [
      for (final cookie in cookies)
        if (acceptsCookieDomain(host: host, domain: cookie.domain)) cookie,
    ];
    if (accepted.isEmpty) return Future.value();
    return _inner.saveFromResponse(uri, accepted);
  }

  @override
  Future<List<Cookie>> loadForRequest(Uri uri) => _inner.loadForRequest(uri);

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
/// - A SINGLE-LABEL domain (`com`, `net`) is always a public suffix: a
///   cookie scoped to it would reach every site under it. Refused.
/// - Otherwise RFC 6265 domain-match: [host] equals the domain, or is a
///   subdomain of it — and that suffix form only for host NAMES, never
///   for an IP address, which must match exactly.
///
/// Known gap, stated so nobody assumes it is closed: multi-label public
/// suffixes (`co.uk`, `com.sa`, `com.eg`) are not caught without a
/// public-suffix list, which is a dependency this has not justified yet.
bool acceptsCookieDomain({required String host, required String? domain}) {
  if (domain == null) return true;
  var d = domain.toLowerCase().trim();
  if (d.startsWith('.')) d = d.substring(1);
  if (d.isEmpty || !d.contains('.')) return false;
  if (host == d) return true;
  if (InternetAddress.tryParse(host) != null) return false;
  return host.endsWith('.$d');
}
