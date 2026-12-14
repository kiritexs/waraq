// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// The app's in-app browser: one WebView, used by the source sign-in
// ("globe") screen and the Cloudflare solver, with the same settings and
// the same guard against what a source's ad scripts try to do.
//
// Why a guard: these screens load a source's real site with its scripts
// running (the reader never does — plugins fetch the HTML and keep the
// text). Some sites carry ad scripts; Novels Paradise's pop-under tried to
// push a download that Bitdefender blocked as a "potentially unwanted
// app" inside the Windows app's WebView2 (2026-12-14). So this browser:
//
//   * never opens a new window. `onCreateWindow` claims every request and
//     opens nothing — on Windows, leaving it unclaimed makes the plugin
//     load the pop-up INTO this view, replacing the page;
//   * refuses downloads where the platform lets the app see them
//     (Android, iOS, macOS — `onDownloadStartRequest`);
//   * refuses navigating to installers and archives on every platform
//     (`shouldOverrideUrlLoading`) — the only download guard that reaches
//     Windows, whose plugin (flutter_inappwebview_windows 0.6.0) has no
//     download hook at all.
//
// Settings are shared too: JS + cookies + DOM storage on (Cloudflare's
// challenge needs all three), and NO custom user agent — a custom UA drops
// Android's sec-ch-ua client hints and Cloudflare hard-blocks the mismatch
// (see cloudflare_webview_screen.dart).

import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/generated/app_localizations.dart';
import '../../../widgets/adaptive/adaptive.dart';
import '../../../widgets/app_toast.dart';
import '../../../widgets/error_state.dart';
import '../data/web_view_profile.dart';

/// File types a sign-in page never needs to hand over: programs,
/// installers, scripts that run outside the browser, disk images and
/// archives.
const Set<String> kBlockedDownloadExtensions = {
  'exe', 'msi', 'msix', 'msixbundle', 'appx', 'appxbundle', 'bat', 'cmd', //
  'com', 'scr', 'pif', 'ps1', 'vbs', 'vbe', 'wsf', 'hta', 'jar', 'lnk', //
  'apk', 'apks', 'xapk', 'aab', 'dmg', 'pkg', 'deb', 'rpm', 'appimage', //
  'iso', 'img', 'zip', 'rar', '7z', 'tar', 'gz', 'bz2', 'xz', 'cab',
};

/// Whether [url] points at a file of a [kBlockedDownloadExtensions] type.
bool looksLikeBlockedDownload(Uri? url) {
  if (url == null) return false;
  final path = url.path.toLowerCase();
  final dot = path.lastIndexOf('.');
  if (dot < 0 || dot < path.lastIndexOf('/')) return false;
  return kBlockedDownloadExtensions.contains(path.substring(dot + 1));
}

class GuardedWebView extends StatefulWidget {
  const GuardedWebView({
    super.key,
    required this.url,
    this.onWebViewCreated,
    this.onProgressChanged,
    this.onLoadStop,
    this.onUpdateVisitedHistory,
  });

  final Uri url;
  final void Function(InAppWebViewController controller)? onWebViewCreated;
  final void Function(InAppWebViewController controller, int progress)?
  onProgressChanged;
  final void Function(InAppWebViewController controller, WebUri? url)?
  onLoadStop;
  final void Function(
    InAppWebViewController controller,
    WebUri? url,
    bool? isReload,
  )?
  onUpdateVisitedHistory;

  @override
  State<GuardedWebView> createState() => _GuardedWebViewState();
}

class _GuardedWebViewState extends State<GuardedWebView> {
  /// The shared browser profile (Windows; null elsewhere) — every browser
  /// must open in it. Resolved once; quick after the app's first browser.
  late Future<WebViewEnvironment?> _environment = webViewEnvironment();

  void _retry() => setState(() => _environment = webViewEnvironment());

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<WebViewEnvironment?>(
      future: _environment,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: AdaptiveProgressIndicator());
        }
        // Without the shared profile, WebView2 would quietly start a second
        // one next to the exe — show the failure instead.
        if (snapshot.hasError ||
            (usesWebViewProfile && snapshot.data == null)) {
          return ErrorState(
            message: AppLocalizations.of(context).webViewStartFailed,
            onRetry: _retry,
          );
        }
        return _browser(context, snapshot.data);
      },
    );
  }

  Widget _browser(BuildContext context, WebViewEnvironment? environment) {
    final url = widget.url;
    final onWebViewCreated = widget.onWebViewCreated;
    final onProgressChanged = widget.onProgressChanged;
    final onLoadStop = widget.onLoadStop;
    final onUpdateVisitedHistory = widget.onUpdateVisitedHistory;
    final t = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.maybeOf(context);
    // The same words twice refresh one card instead of stacking, so a page
    // that keeps trying shows one notice.
    void tell(String message) =>
        messenger?.showInfoToast(message, icon: Icons.shield_outlined);

    return InAppWebView(
      webViewEnvironment: environment,
      initialUrlRequest: URLRequest(url: WebUri(url.toString())),
      initialSettings: InAppWebViewSettings(
        javaScriptEnabled: true,
        thirdPartyCookiesEnabled: true, // Android — Cloudflare needs it
        sharedCookiesEnabled: true, // iOS — share the cookie store
        domStorageEnabled: true,
        databaseEnabled: true,
        cacheEnabled: true,
        clearCache: false,
        incognito: false,
        // Pop-ups: scripts may not open windows on their own, and every
        // request that does arrive goes to `onCreateWindow`, which opens
        // nothing. `supportMultipleWindows` is what routes Android's
        // requests there — without it Android loads them in this view.
        javaScriptCanOpenWindowsAutomatically: false,
        supportMultipleWindows: true,
        useOnDownloadStart: true,
        useShouldOverrideUrlLoading: true,
      ),
      onWebViewCreated: onWebViewCreated,
      onProgressChanged: onProgressChanged,
      onLoadStop: onLoadStop,
      onUpdateVisitedHistory: onUpdateVisitedHistory,
      onCreateWindow: (controller, request) async {
        tell(t.webViewBlockedPopup);
        // Claimed and never opened: refused on every platform.
        return true;
      },
      onDownloadStartRequest: (controller, request) =>
          tell(t.webViewBlockedDownload),
      shouldOverrideUrlLoading: (controller, action) async {
        if (looksLikeBlockedDownload(action.request.url)) {
          tell(t.webViewBlockedDownload);
          return NavigationActionPolicy.CANCEL;
        }
        return NavigationActionPolicy.ALLOW;
      },
    );
  }
}
