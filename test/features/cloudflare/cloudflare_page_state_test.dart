// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// The in-app Cloudflare solve counts a pass only when the site's own page
// is showing — a leftover clearance cookie over the check page is not one.
import 'package:flutter_test/flutter_test.dart';
import 'package:novel/features/cloudflare/ui/cloudflare_webview_screen.dart';

void main() {
  test('reads the page script\'s answer, quoted or not', () {
    expect(cloudflarePageStateFrom('site'), CloudflarePageState.site);
    expect(cloudflarePageStateFrom('"site"'), CloudflarePageState.site);
    expect(cloudflarePageStateFrom('blocked'), CloudflarePageState.blocked);
    expect(cloudflarePageStateFrom('challenge'), CloudflarePageState.challenge);
  });

  test('anything unexpected waits, rather than applying too early', () {
    expect(cloudflarePageStateFrom(null), CloudflarePageState.loading);
    expect(cloudflarePageStateFrom(''), CloudflarePageState.loading);
    expect(cloudflarePageStateFrom('undefined'), CloudflarePageState.loading);
    expect(cloudflarePageStateFrom('loading'), CloudflarePageState.loading);
  });
}
