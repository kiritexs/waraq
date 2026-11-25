// Platform-aware Cloudflare solve dispatcher.
//
// Mobile (Android/iOS) → in-app WebView that auto-extracts the
// `cf_clearance` cookie + UA (no manual paste).
// Desktop / web / everything else → the universal cookie-paste flow.
//
// Both routes end at the same `CloudflareCookieService.applyClearance`,
// so persistence + UA-pinning are identical; only the acquisition UX
// differs. Callers (`CloudflareErrorState`) use this single entry point
// and don't care which one ran.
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
Future<bool?> solveCloudflare(BuildContext context, Uri url) {
  final useWebView =
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);
  return Navigator.of(context).push<bool>(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => useWebView
          ? CloudflareWebViewScreen(url: url)
          : CloudflareSolveScreen(url: url),
    ),
  );
}
