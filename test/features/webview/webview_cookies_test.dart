// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// A cookie set for a domain reaches that host and its subdomains — and
// nothing else. Used to pick a site's cookies out of the whole browser
// profile on Windows.
import 'package:flutter_test/flutter_test.dart';
import 'package:novel/features/webview/ui/webview_cookies.dart';

void main() {
  test('the same host, with or without the leading dot', () {
    expect(cookieDomainMatches('chikari.moe', '.chikari.moe'), isTrue);
    expect(cookieDomainMatches('chikari.moe', 'chikari.moe'), isTrue);
    expect(cookieDomainMatches('Chikari.MOE', '.chikari.moe'), isTrue);
  });

  test('a subdomain gets its parent domain\'s cookies', () {
    expect(cookieDomainMatches('api.chikari.moe', '.chikari.moe'), isTrue);
    expect(cookieDomainMatches('www.chikari.moe', 'chikari.moe'), isTrue);
  });

  test('other sites, look-alikes and parents do not', () {
    expect(cookieDomainMatches('chikari.moe', '.other.moe'), isFalse);
    expect(cookieDomainMatches('notchikari.moe', '.chikari.moe'), isFalse);
    expect(cookieDomainMatches('chikari.moe', '.api.chikari.moe'), isFalse);
    expect(cookieDomainMatches('chikari.moe', ''), isFalse);
  });

  group('the site a cookie belongs to', () {
    test('uses the Public Suffix List, not the last two labels', () {
      expect(registrableDomainOf('a.example.co.uk'), 'example.co.uk');
      expect(registrableDomainOf('www.royalroad.com'), 'royalroad.com');
      expect(registrableDomainOf('chikari.moe'), 'chikari.moe');
      expect(registrableDomainOf('127.0.0.1'), '127.0.0.1');
    });

    test('deleting tries every level up to the site, never the suffix', () {
      expect(cookieDomainsFor('a.b.example.com'), {
        'a.b.example.com',
        '.a.b.example.com',
        'b.example.com',
        '.b.example.com',
        'example.com',
        '.example.com',
      });
      final uk = cookieDomainsFor('www.example.co.uk');
      expect(uk, contains('.example.co.uk'));
      expect(uk, isNot(contains('co.uk')));
      expect(uk, isNot(contains('.co.uk')));
    });
  });

  group('reading DevTools cookies', () {
    final url = Uri.parse('https://www.royalroad.com/fictions');

    Map<String, Object?> cookie(
      String name,
      String value, {
      String domain = '.royalroad.com',
      num expires = 2000000000,
      Object? partitionKey,
    }) => {
      'name': name,
      'value': value,
      'domain': domain,
      'expires': expires,
      'partitionKey': ?partitionKey,
    };

    test('skips a pass partitioned under another site', () {
      final got = cdpCookiesFor({
        'cookies': [
          cookie(
            'cf_clearance',
            'embedded',
            partitionKey: {'topLevelSite': 'https://other.com'},
          ),
          cookie(
            'cf_clearance',
            'ours',
            expires: 1000,
            partitionKey: {'topLevelSite': 'https://royalroad.com'},
          ),
        ],
      }, url);
      expect(got.map((c) => c.value), ['ours']);
    });

    test('of two with the same name, the later expiry wins', () {
      final got = cdpCookiesFor({
        'cookies': [
          cookie('cf_clearance', 'old', expires: 1000),
          cookie('cf_clearance', 'new', expires: 2000),
          cookie('session', 'x', domain: '.other.com'),
        ],
      }, url);
      expect(got, [(name: 'cf_clearance', value: 'new')]);
    });
  });
}
