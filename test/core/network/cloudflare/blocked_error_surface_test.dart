// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// What the UI is allowed to offer for a Cloudflare block.
//
// The challenge path puts a "Solve Cloudflare" button on the error and
// opens a WebView. For a block there is no puzzle, so that button opens
// a page that can never succeed — the user works it, nothing happens,
// and the app looks broken rather than rate-limited.

import 'package:flutter_test/flutter_test.dart';

import 'package:novel/core/network/cloudflare/cloudflare_exception.dart';
import 'package:novel/core/utils/error_messages.dart';

void main() {
  final url = Uri.parse('https://example.test/chapter/1');

  test('a block is recognised as one', () {
    expect(isCloudflareBlocked(CloudflareBlockedException(url)), isTrue);
  });

  test('it survives the worker -> main string round trip', () {
    // Errors cross the isolate boundary stringified into a
    // PluginException, which is why the marker exists at all.
    final wrapped =
        'PluginException(src): ${CloudflareBlockedException(url)}';
    expect(isCloudflareBlocked(wrapped), isTrue);
  });

  test('a block offers NO solve URL', () {
    expect(
      cloudflareUrlFromError(CloudflareBlockedException(url)),
      isNull,
      reason: 'a "Solve Cloudflare" button on an unsolvable ban',
    );
    expect(isCloudflareError(CloudflareBlockedException(url)), isFalse);
  });

  test('a challenge still does', () {
    expect(cloudflareUrlFromError(CloudflareException(url)), url);
    expect(isCloudflareError(CloudflareException(url)), isTrue);
  });

  test('an unrelated error is neither', () {
    expect(isCloudflareBlocked(Exception('boom')), isFalse);
    expect(cloudflareUrlFromError(Exception('boom')), isNull);
  });
}
