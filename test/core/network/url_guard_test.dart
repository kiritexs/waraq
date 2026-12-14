// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// SSRF guard + header sanitization — security-critical, untrusted
// plugin input. Pins every block rule and the false-allow guards.

import 'package:flutter_test/flutter_test.dart';
import 'package:novel/core/network/url_guard.dart';

void main() {
  group('pluginUrlRejectionReason — allows', () {
    test('public https + http hosts', () {
      expect(pluginUrlRejectionReason('https://example.com/novel/1'), isNull);
      expect(pluginUrlRejectionReason('http://example.com'), isNull);
    });

    test('a public IPv4 literal', () {
      expect(pluginUrlRejectionReason('https://8.8.8.8/x'), isNull);
    });

    test('a public-ish IPv4 just outside private ranges', () {
      // 172.32 is OUTSIDE the 172.16–172.31 private block.
      expect(pluginUrlRejectionReason('https://172.32.0.1/x'), isNull);
      // 192.169 is not 192.168.
      expect(pluginUrlRejectionReason('https://192.169.0.1/x'), isNull);
    });

    test('trims surrounding whitespace before parsing', () {
      expect(pluginUrlRejectionReason('  https://example.com  '), isNull);
    });
  });

  group('pluginUrlRejectionReason — blocks', () {
    test('non-http(s) schemes', () {
      expect(pluginUrlRejectionReason('file:///etc/passwd'), isNotNull);
      expect(pluginUrlRejectionReason('data:text/html,x'), isNotNull);
      expect(pluginUrlRejectionReason('ftp://example.com'), isNotNull);
      expect(pluginUrlRejectionReason('javascript:alert(1)'), isNotNull);
    });

    test('localhost + .localhost', () {
      expect(pluginUrlRejectionReason('http://localhost/x'), isNotNull);
      expect(pluginUrlRejectionReason('http://api.localhost/x'), isNotNull);
    });

    test('loopback 127.0.0.0/8', () {
      expect(pluginUrlRejectionReason('http://127.0.0.1/x'), isNotNull);
      expect(pluginUrlRejectionReason('http://127.5.6.7/x'), isNotNull);
    });

    test('private ranges 10/8, 192.168/16, 172.16-31/12', () {
      expect(pluginUrlRejectionReason('http://10.0.0.1/x'), isNotNull);
      expect(pluginUrlRejectionReason('http://192.168.1.1/x'), isNotNull);
      expect(pluginUrlRejectionReason('http://172.16.0.1/x'), isNotNull);
      expect(pluginUrlRejectionReason('http://172.31.255.255/x'), isNotNull);
    });

    test('cloud-metadata / link-local 169.254 + 0.0.0.0/8', () {
      expect(pluginUrlRejectionReason('http://169.254.169.254/x'), isNotNull);
      expect(pluginUrlRejectionReason('http://0.0.0.0/x'), isNotNull);
    });

    test('IPv6 loopback / ULA / link-local', () {
      expect(pluginUrlRejectionReason('http://[::1]/x'), isNotNull);
      expect(pluginUrlRejectionReason('http://[fc00::1]/x'), isNotNull);
      expect(pluginUrlRejectionReason('http://[fd12:3456::1]/x'), isNotNull);
      expect(pluginUrlRejectionReason('http://[fe80::1]/x'), isNotNull);
    });

    test('malformed URL + missing host', () {
      expect(pluginUrlRejectionReason('::::'), isNotNull);
      expect(pluginUrlRejectionReason('https://'), isNotNull);
    });

    test('alternate IPv4 encodings of loopback/private (SSRF bypass)', () {
      // Whole-host decimal + hex 127.0.0.1
      expect(pluginUrlRejectionReason('http://2130706433/x'), isNotNull);
      expect(pluginUrlRejectionReason('http://0x7f000001/x'), isNotNull);
      // Whole-host decimal 192.168.0.1
      expect(pluginUrlRejectionReason('http://3232235521/x'), isNotNull);
      // Dotted with octal / hex octets
      expect(pluginUrlRejectionReason('http://0177.0.0.1/x'), isNotNull);
      expect(pluginUrlRejectionReason('http://0x7f.0.0.1/x'), isNotNull);
    });

    test('IPv4-mapped IPv6 loopback / metadata', () {
      expect(
        pluginUrlRejectionReason('http://[::ffff:127.0.0.1]/x'),
        isNotNull,
      );
      expect(
        pluginUrlRejectionReason('http://[::ffff:169.254.169.254]/x'),
        isNotNull,
      );
    });
  });

  group('pluginUrlRejectionReason — still allows non-IP look-alikes', () {
    test('an all-hex-ish hostname that is NOT a valid 4-octet IP', () {
      // 'dead'/'beef' exceed 255 and there aren't 4 octets → treated as a
      // hostname, not an IP, so it is NOT blocked.
      expect(pluginUrlRejectionReason('https://dead.beef/x'), isNull);
    });

    test('a public whole-host integer is allowed', () {
      // 134744072 = 8.8.8.8 (public) → allowed.
      expect(pluginUrlRejectionReason('http://134744072/x'), isNull);
    });
  });

  group('isSafePluginUrl', () {
    test('is the boolean inverse of the rejection reason', () {
      expect(isSafePluginUrl('https://example.com'), isTrue);
      expect(isSafePluginUrl('http://127.0.0.1'), isFalse);
      expect(isSafePluginUrl('file:///x'), isFalse);
    });
  });

  group('sanitizePluginHeaders', () {
    test('null in → null out', () {
      expect(sanitizePluginHeaders(null), isNull);
    });

    test('keeps clean headers untouched', () {
      final out = sanitizePluginHeaders({
        'User-Agent': 'X',
        'Referer': 'https://example.com',
      });
      expect(out, {'User-Agent': 'X', 'Referer': 'https://example.com'});
    });

    test('strips Host + Content-Length (case-insensitive)', () {
      final out = sanitizePluginHeaders({
        'host': 'evil.com',
        'Content-Length': '999',
        'Accept': '*/*',
      });
      expect(out, {'Accept': '*/*'});
    });

    test('strips header injection via CR/LF in name or value', () {
      final out = sanitizePluginHeaders({
        'X-Good': 'ok',
        'X-Bad\r\nInjected': 'y',
        'X-Smuggle': 'a\r\nGET /evil',
      });
      expect(out, {'X-Good': 'ok'});
    });

    test('all-blocked → null (so Dio falls back to defaults)', () {
      expect(sanitizePluginHeaders({'host': 'x'}), isNull);
      expect(sanitizePluginHeaders(<String, dynamic>{}), isNull);
    });
  });

  test('kMaxPluginResponseBytes is a sane upper bound (16 MB)', () {
    expect(kMaxPluginResponseBytes, 16 * 1024 * 1024);
  });
}
