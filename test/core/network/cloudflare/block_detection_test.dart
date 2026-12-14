// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Telling "prove you are human" apart from "no".
//
// A Cloudflare CHALLENGE is solvable and the app offers a WebView. A
// BLOCK — rate limit or ban — is not, and nothing but waiting helps.
// Only the challenge case existed, and the gap was not cosmetic: a ban
// arrives as HTTP 429 with an "Error 1015" page, which matches none of
// the challenge signals (403/503 plus wording like "just a moment").
// So the refusal page was handed to the plugin as real content, parsed,
// and RENDERED AS THE CHAPTER. Downloading while blocked wrote it to
// disk as the chapter's text.
//
// The opposite mistake matters just as much. "You have been blocked" is
// a sentence that appears in novels, so a Cloudflare fingerprint is
// required before any wording counts.

import 'package:flutter_test/flutter_test.dart';

import 'package:novel/core/network/cloudflare/cloudflare_detector.dart';

Map<String, List<String>> cf({String? mitigated, bool ray = true}) => {
  'server': ['cloudflare'],
  if (ray) 'cf-ray': ['8f2a1b'],
  if (mitigated != null) 'cf-mitigated': [mitigated],
};

const _rateLimitPage = '''
<!DOCTYPE html><html><head><title>Access denied</title></head>
<body><h1>Error 1015</h1><p>You are being rate limited</p>
<p>This website is using a security service to protect itself.</p></body></html>
''';

void main() {
  group('a block is recognised', () {
    test('429 from Cloudflare, whatever the body says', () {
      expect(
        isCloudflareBlock(statusCode: 429, headers: cf(), body: _rateLimitPage),
        isTrue,
      );
      expect(
        isCloudflareBlock(statusCode: 429, headers: cf(), body: 'anything'),
        isTrue,
        reason: '429 from Cloudflare is rate limiting by definition',
      );
    });

    test('the 1015 page on a 403', () {
      expect(
        isCloudflareBlock(statusCode: 403, headers: cf(), body: _rateLimitPage),
        isTrue,
      );
    });

    test('an explicit non-challenge mitigation', () {
      expect(
        isCloudflareBlock(statusCode: 403, headers: cf(mitigated: 'block')),
        isTrue,
      );
    });

    test('cf-ray alone is enough of a fingerprint', () {
      // An intermediary can rewrite `server`; `cf-ray` is on everything
      // Cloudflare serves.
      expect(
        isCloudflareBlock(
          statusCode: 429,
          headers: {
            'cf-ray': ['8f2a1b'],
          },
        ),
        isTrue,
      );
    });
  });

  group('a block is NOT confused with a challenge', () {
    test('the challenge detector still ignores a ban', () {
      // Documents the actual gap: this returning false is what let the
      // ban page through as content.
      expect(
        isCloudflareChallenge(
          statusCode: 429,
          headers: cf(),
          body: _rateLimitPage,
        ),
        isFalse,
      );
    });

    test('a real challenge is not reported as a block', () {
      const challenge =
          '<html><body>Just a moment... <script '
          'src="/cdn-cgi/challenge-platform/x"></script></body></html>';
      expect(
        isCloudflareChallenge(
          statusCode: 503,
          headers: cf(mitigated: 'challenge'),
          body: challenge,
        ),
        isTrue,
      );
      expect(
        isCloudflareBlock(
          statusCode: 503,
          headers: cf(mitigated: 'challenge'),
          body: challenge,
        ),
        isFalse,
        reason: 'a solvable challenge was reported as an unsolvable ban',
      );
    });
  });

  group('real content is never thrown away', () {
    test('a chapter that quotes the wording, served 200', () {
      // The failure that would be worse than the bug: losing a chapter
      // because it contains a sentence.
      const chapter =
          '<html><body><p>"You have been blocked," the guard said. '
          '"Sorry, you have been blocked from the inner city."</p>'
          '</body></html>';
      expect(
        isCloudflareBlock(statusCode: 200, headers: cf(), body: chapter),
        isFalse,
        reason: 'a chapter was discarded for quoting a ban page',
      );
    });

    test('a 429 from a site that is NOT behind Cloudflare', () {
      expect(
        isCloudflareBlock(
          statusCode: 429,
          headers: {
            'server': ['nginx'],
          },
          body: 'slow down',
        ),
        isFalse,
      );
    });

    test('an ordinary 404 from a Cloudflare site', () {
      expect(
        isCloudflareBlock(
          statusCode: 404,
          headers: cf(),
          body: '<html><body>Not found</body></html>',
        ),
        isFalse,
      );
    });

    test('no headers at all', () {
      expect(
        isCloudflareBlock(statusCode: 429, body: _rateLimitPage),
        isFalse,
        reason: 'without a Cloudflare fingerprint this is a guess',
      );
    });
  });
}
