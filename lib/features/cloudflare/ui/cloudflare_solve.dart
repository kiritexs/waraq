// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Platform-aware Cloudflare solve dispatcher.
//
// Where the app has an in-app browser (Android, iOS, macOS, Windows), the
// check is passed there first: the WebView auto-extracts the
// `cf_clearance` cookie + UA, nothing to paste. On desktop that screen also
// offers "Solve in your browser instead" — some sites refuse an embedded
// browser — which opens the manual cookie-paste screen, its User-Agent
// filled from the user's browser (`BrowserUserAgentCapture`). Linux and
// web, with no in-app browser, go straight to the manual screen.
//
// Every route ends at the same `CloudflareCookieService.applyClearance`,
// so persistence + UA-pinning are identical; only the acquisition UX
// differs. Callers (`CloudflareErrorState`) use this single entry point.
//
// `defaultTargetPlatform` (not `dart:io`'s `Platform`) keeps this
// web-safe — `Platform` throws on web.

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'cloudflare_solve_screen.dart';
import 'cloudflare_webview_screen.dart';

/// Opens the right solve flow for [url]. Resolves to `true` when a
/// clearance was applied (caller should retry its fetch), `false`/`null`
/// otherwise.
Future<bool?> solveCloudflare(BuildContext context, Uri url) async {
  final platform = defaultTargetPlatform;
  final desktop =
      platform == TargetPlatform.windows || platform == TargetPlatform.macOS;
  final inApp =
      !kIsWeb &&
      (desktop ||
          platform == TargetPlatform.android ||
          platform == TargetPlatform.iOS);
  final navigator = Navigator.of(context);
  Future<bool?> manual() => navigator.push<bool>(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => CloudflareSolveScreen(url: url),
    ),
  );
  if (!inApp) return manual();
  final outcome = await navigator.push<Object?>(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => CloudflareWebViewScreen(url: url, offerBrowser: desktop),
    ),
  );
  if (outcome == CloudflareWebViewExit.solveInBrowser) return manual();
  return outcome is bool ? outcome : null;
}
