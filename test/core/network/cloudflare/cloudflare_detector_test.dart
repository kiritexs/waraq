// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Pins every Cloudflare-challenge detection signal + the
// false-positive guards (a real novel page, a genuine non-CF 403).

import 'package:flutter_test/flutter_test.dart';
import 'package:novel/core/network/cloudflare/cloudflare_detector.dart';

void main() {
  group('isCloudflareChallenge', () {
    test('detects the explicit cf-mitigated: challenge header', () {
      expect(
        isCloudflareChallenge(
          statusCode: 403,
          headers: {
            'cf-mitigated': ['challenge'],
            'server': ['cloudflare'],
          },
          body: '<html></html>',
        ),
        isTrue,
      );
    });

    test('cf-mitigated fires even on a 200 with no body marker', () {
      expect(
        isCloudflareChallenge(
          statusCode: 200,
          headers: {
            'cf-mitigated': ['challenge'],
          },
        ),
        isTrue,
      );
    });

    test('detects CF server + 503 + interstitial body marker', () {
      expect(
        isCloudflareChallenge(
          statusCode: 503,
          headers: {
            'server': ['cloudflare'],
          },
          body: '<title>Just a moment...</title>',
        ),
        isTrue,
      );
    });

    // Cloudflare injects this script into ORDINARY pages too, and sites
    // put Turnstile on their own login forms: on its own, on a 403, it is
    // a site's error page, not a check to pass.
    test('a bare challenge-platform script on a 403 is not a challenge', () {
      expect(
        isCloudflareChallenge(
          statusCode: 403,
          body: '<script src="/cdn-cgi/challenge-platform/h/b/orchestrate">',
        ),
        isFalse,
      );
      expect(
        isCloudflareChallenge(
          statusCode: 403,
          body: '<div class="cf-turnstile"></div> Members only.',
        ),
        isFalse,
      );
    });

    test('the challenge page itself is still caught on a 403', () {
      expect(
        isCloudflareChallenge(
          statusCode: 403,
          body:
              '<script>window._cf_chl_opt={cvId:"3"};</script>'
              '<script src="/cdn-cgi/challenge-platform/h/b/orchestrate">',
        ),
        isTrue,
      );
    });

    test('detects the legacy "checking your browser" body on a 503', () {
      expect(
        isCloudflareChallenge(
          statusCode: 503,
          body: 'Checking your browser before accessing the site.',
        ),
        isTrue,
      );
    });

    test('header name matching is case-insensitive', () {
      expect(
        isCloudflareChallenge(
          statusCode: 403,
          headers: {
            'CF-Mitigated': ['Challenge'],
          },
        ),
        isTrue,
      );
    });

    test('a normal 200 novel page is NOT a challenge', () {
      expect(
        isCloudflareChallenge(
          statusCode: 200,
          headers: {
            'server': ['cloudflare'],
          },
          body:
              '<html><body><h1>Chapter 1</h1><p>The hero...</p></body></html>',
        ),
        isFalse,
      );
    });

    test('a genuine non-CF 403 (no body marker) is NOT a challenge', () {
      expect(
        isCloudflareChallenge(
          statusCode: 403,
          headers: {
            'server': ['nginx'],
          },
          body: '<html><body>Forbidden</body></html>',
        ),
        isFalse,
      );
    });

    test('a 200 whose body merely says "just a moment" is NOT flagged', () {
      // Status signal is required for body-only markers — a novel titled
      // "Just a Moment" must not false-positive.
      expect(
        isCloudflareChallenge(
          statusCode: 200,
          body: 'Just a moment, the duke whispered.',
        ),
        isFalse,
      );
    });

    test('null everything is not a challenge', () {
      expect(isCloudflareChallenge(), isFalse);
    });
  });
}
