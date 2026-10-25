// A response may only set cookies for its OWN site.
//
// `cookie_jar` stores a cookie under whatever `Domain=` attribute it
// carries, with no check against the host that sent it. RFC 6265 §5.3
// step 6 says to ignore such a cookie outright. Without that check, a
// response from one site — any plugin can make the app request any site —
// could plant cookies for an unrelated one: session fixation against the
// sources the user actually reads, the very cookies (`cf_clearance`
// included) the app relies on.

import 'dart:io';

import 'package:cookie_jar/cookie_jar.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:novel/core/network/domain_checked_cookie_jar.dart';

Cookie _cookie(String name, {String? domain}) {
  final c = Cookie(name, 'v')..path = '/';
  if (domain != null) c.domain = domain;
  return c;
}

Future<List<String>> _namesFor(CookieJar jar, String url) async =>
    (await jar.loadForRequest(Uri.parse(url))).map((c) => c.name).toList();

void main() {
  late CookieJar jar;
  setUp(() => jar = DomainCheckedCookieJar(CookieJar()));

  test('DROPS a cookie a site sets for an UNRELATED domain', () async {
    await jar.saveFromResponse(Uri.parse('https://evil.test/'), [
      _cookie('session', domain: 'victim.test'),
    ]);
    expect(
      await _namesFor(jar, 'https://victim.test/'),
      isEmpty,
      reason: 'evil.test planted a cookie the victim site would receive',
    );
  });

  test('keeps a cookie for the host that set it', () async {
    await jar.saveFromResponse(Uri.parse('https://site.test/'), [
      _cookie('a', domain: 'site.test'),
    ]);
    expect(await _namesFor(jar, 'https://site.test/'), ['a']);
  });

  test('keeps a cookie a subdomain sets for its PARENT domain', () async {
    // www.site.test may scope a cookie to site.test — that is the normal,
    // legitimate use of the attribute.
    await jar.saveFromResponse(Uri.parse('https://www.site.test/'), [
      _cookie('a', domain: '.site.test'),
    ]);
    expect(await _namesFor(jar, 'https://site.test/'), ['a']);
  });

  test('keeps a host-only cookie (no Domain attribute)', () async {
    // How the Cloudflare solve stores cf_clearance — must keep working.
    await jar.saveFromResponse(Uri.parse('https://site.test/'), [
      _cookie('cf_clearance'),
    ]);
    expect(await _namesFor(jar, 'https://site.test/'), ['cf_clearance']);
  });

  test('DROPS a single-label "supercookie" domain like `test`', () async {
    // Domain=com from evil.com would reach EVERY .com site. Without a
    // public-suffix list we cannot catch every public suffix, but a
    // single-label domain is always one.
    await jar.saveFromResponse(Uri.parse('https://evil.test/'), [
      _cookie('super', domain: 'test'),
    ]);
    expect(await _namesFor(jar, 'https://other.test/'), isEmpty);
  });

  test('an IP host may not suffix-match a Domain attribute', () async {
    // Domain-matching by suffix is for host NAMES; RFC 6265 requires an
    // exact match for an IP address.
    await jar.saveFromResponse(Uri.parse('http://10.0.0.5/'), [
      _cookie('a', domain: '0.0.5'),
    ]);
    expect(await _namesFor(jar, 'http://10.0.0.5/'), isEmpty);
  });

  test('a mixed batch keeps the good cookies and drops only the bad', () async {
    await jar.saveFromResponse(Uri.parse('https://site.test/'), [
      _cookie('ok'),
      _cookie('planted', domain: 'victim.test'),
    ]);
    expect(await _namesFor(jar, 'https://site.test/'), ['ok']);
    expect(await _namesFor(jar, 'https://victim.test/'), isEmpty);
  });
}
