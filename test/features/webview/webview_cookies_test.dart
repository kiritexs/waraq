// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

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
}
