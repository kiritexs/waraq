// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// The public-suffix matcher, on the bundled Mozilla list.
//
// The cases follow the list's own published test set
// (publicsuffix.org, `checkPublicSuffix`) for the tricky rules — wildcards,
// exceptions to wildcards, internationalised names — plus the suffixes this
// app's Arabic sources actually sit under.

import 'package:flutter_test/flutter_test.dart';

import 'package:novel/core/network/public_suffix.dart';

void main() {
  final psl = PublicSuffixList.bundled;

  group('publicSuffixOf', () {
    test('ordinary and multi-label suffixes', () {
      expect(psl.publicSuffixOf('example.com'), 'com');
      expect(psl.publicSuffixOf('news.example.co.uk'), 'co.uk');
      expect(psl.publicSuffixOf('kolnovel.com.sa'), 'com.sa');
      expect(psl.publicSuffixOf('site.com.eg'), 'com.eg');
      expect(psl.publicSuffixOf('test.ac'), 'ac');
      expect(psl.publicSuffixOf('test.k12.ak.us'), 'k12.ak.us');
    });

    test('the PRIVATE section counts, as it does in browsers', () {
      expect(psl.publicSuffixOf('someone.github.io'), 'github.io');
      expect(psl.publicSuffixOf('b.example.uk.com'), 'uk.com');
    });

    test('a wildcard matches exactly one label', () {
      expect(psl.publicSuffixOf('c.mm'), 'c.mm');
      expect(psl.publicSuffixOf('b.c.mm'), 'c.mm');
      expect(psl.publicSuffixOf('c.kobe.jp'), 'c.kobe.jp');
      expect(psl.publicSuffixOf('b.c.kobe.jp'), 'c.kobe.jp');
    });

    test('an exception beats the wildcard it carves out of', () {
      expect(psl.publicSuffixOf('www.ck'), 'ck');
      expect(psl.publicSuffixOf('www.www.ck'), 'ck');
      expect(psl.publicSuffixOf('test.ck'), 'test.ck');
      expect(psl.publicSuffixOf('city.kobe.jp'), 'kobe.jp');
      expect(psl.publicSuffixOf('www.city.kobe.jp'), 'kobe.jp');
    });

    test('the longest matching rule wins', () {
      expect(psl.publicSuffixOf('test.kyoto.jp'), 'kyoto.jp');
      expect(psl.publicSuffixOf('test.ide.kyoto.jp'), 'ide.kyoto.jp');
    });

    test('an unlisted TLD is a suffix on its own (the implicit * rule)', () {
      expect(psl.publicSuffixOf('example.notarealtld'), 'notarealtld');
      expect(psl.publicSuffixOf('localhost'), 'localhost');
    });

    test('internationalised rules match in Unicode and in punycode', () {
      // 公司.cn, and 食狮.公司.cn under it.
      expect(psl.publicSuffixOf('食狮.公司.cn'), '公司.cn');
      expect(psl.publicSuffixOf('shishi.xn--55qx5d.cn'), 'xn--55qx5d.cn');
      // السعودية — Saudi Arabia's Arabic TLD, as a Set-Cookie header
      // would carry it.
      expect(
        psl.publicSuffixOf('example.xn--mgberp4a5d4ar'),
        'xn--mgberp4a5d4ar',
      );
    });

    test('case and stray dots are ignored', () {
      expect(psl.publicSuffixOf('.News.Example.CO.UK.'), 'co.uk');
    });
  });

  group('isPublicSuffix', () {
    test('a suffix is one; a site under it is not', () {
      for (final suffix in ['com', 'co.uk', 'com.sa', 'github.io', 'c.mm']) {
        expect(psl.isPublicSuffix(suffix), isTrue, reason: suffix);
      }
      for (final site in [
        'example.com',
        'example.co.uk',
        'kolnovel.com.sa',
        'someone.github.io',
        'www.ck',
      ]) {
        expect(psl.isPublicSuffix(site), isFalse, reason: site);
      }
    });
  });
}
