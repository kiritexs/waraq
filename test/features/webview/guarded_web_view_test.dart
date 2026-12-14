// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// The in-app browser refuses to navigate to installers and archives —
// the one download guard that also reaches Windows, whose WebView plugin
// has no download hook (a pop-under on Novels Paradise tried to push a
// file Bitdefender flagged as a potentially unwanted app).
import 'package:flutter_test/flutter_test.dart';
import 'package:novel/features/webview/ui/guarded_web_view.dart';

void main() {
  bool blocked(String url) => looksLikeBlockedDownload(Uri.parse(url));

  test('installers, apps and archives are refused', () {
    for (final url in [
      'https://ads.example/setup.exe',
      'https://x.test/App.MSI',
      'https://x.test/get/app-release.apk',
      'https://x.test/a/b/pack.zip?token=1',
      'https://x.test/tool.dmg#x',
      'https://x.test/run.ps1',
    ]) {
      expect(blocked(url), isTrue, reason: url);
    }
  });

  test('pages, scripts the page runs, and images are not', () {
    for (final url in [
      'https://novelsparadise.site/',
      'https://novelsparadise.site/np-light/novel/an-extra',
      'https://x.test/chapter.html',
      'https://x.test/app.js',
      'https://x.test/cover.webp',
      'https://x.test/v1.2/latest', // a dot in a folder, not a file type
      'https://challenges.cloudflare.com/cdn-cgi/challenge-platform/h/b',
    ]) {
      expect(blocked(url), isFalse, reason: url);
    }
  });

  test('no address is not a download', () {
    expect(looksLikeBlockedDownload(null), isFalse);
  });
}
