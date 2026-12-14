// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// A response may only set cookies for its OWN site — never for a public
// suffix like co.uk or com.sa that every site under it would share.
//
// `cookie_jar` stores a cookie under whatever `Domain=` attribute it
// carries, with no check against the host that sent it. RFC 6265 §5.3
// step 6 says to ignore such a cookie outright. Without that check, a
// response from one site — any plugin can make the app request any site —
// could plant cookies for an unrelated one: session fixation against the
// sources the user actually reads, the very cookies (`cf_clearance`
// included) the app relies on.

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
    // Domain=com from evil.com would reach EVERY .com site. A single
    // label is always a public suffix (the list's implicit `*` rule).
    await jar.saveFromResponse(Uri.parse('https://evil.test/'), [
      _cookie('super', domain: 'test'),
    ]);
    expect(await _namesFor(jar, 'https://other.test/'), isEmpty);
  });

  group('multi-label public suffixes', () {
    // The gap a single-label check left open: co.uk, com.sa and com.eg are
    // as public as com — anyone registers under them — and many of the
    // Arabic sources this app reads live there.
    for (final (suffix, evil, victim) in [
      ('co.uk', 'evil.co.uk', 'victim.co.uk'),
      ('com.sa', 'evil.com.sa', 'victim.com.sa'),
      ('com.eg', 'evil.com.eg', 'victim.com.eg'),
      // PRIVATE section: browsers treat it as public too.
      ('github.io', 'evil.github.io', 'victim.github.io'),
    ]) {
      test('DROPS Domain=$suffix from $evil', () async {
        await jar.saveFromResponse(Uri.parse('https://$evil/'), [
          _cookie('super', domain: suffix),
        ]);
        expect(
          await _namesFor(jar, 'https://$victim/'),
          isEmpty,
          reason: '$evil set a cookie every $suffix site would receive',
        );
      });
    }

    test('a site under one still scopes cookies to its own domain', () async {
      await jar.saveFromResponse(Uri.parse('https://www.kolnovel.com.sa/'), [
        _cookie('a', domain: '.kolnovel.com.sa'),
      ]);
      expect(await _namesFor(jar, 'https://kolnovel.com.sa/'), ['a']);
      expect(await _namesFor(jar, 'https://other.com.sa/'), isEmpty);
    });

    test('a host that IS a suffix keeps the cookie, host-only', () async {
      // RFC 6265 §5.3 step 5: a site served at github.io itself may set
      // Domain=github.io, but only for itself — never for the sites under it.
      await jar.saveFromResponse(Uri.parse('https://github.io/'), [
        _cookie('own', domain: 'github.io'),
      ]);
      expect(await _namesFor(jar, 'https://github.io/'), ['own']);
      expect(await _namesFor(jar, 'https://someone.github.io/'), isEmpty);
    });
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

  test('an expired cookie is not sent, even a Secure one over https', () async {
    // cookie_jar alone sends an expired Secure cookie over https.
    final jar = DomainCheckedCookieJar(CookieJar());
    final uri = Uri.parse('https://chikari.moe/');
    await jar.saveFromResponse(uri, [
      Cookie('cf_clearance', 'old')
        ..secure = true
        ..expires = DateTime.now().subtract(const Duration(days: 1)),
      Cookie('fresh', 'yes')
        ..secure = true
        ..expires = DateTime.now().add(const Duration(days: 1)),
    ]);
    expect((await jar.loadForRequest(uri)).map((c) => c.name), ['fresh']);
  });
}
