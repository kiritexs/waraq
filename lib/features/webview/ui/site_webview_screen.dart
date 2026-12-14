// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Generic in-app WebView for signing into (or just browsing) a source —
// the LNReader-style "globe" action, available for EVERY source, not just
// one. The user opens the site, logs into their account, then taps Done;
// we capture ALL of that host's cookies into the shared cookie jar (+ pin
// the UA) so every later request to that source is authenticated. This is
// the global login mechanism: the jar attaches the captured cookies per
// host automatically, so no plugin code or per-source wiring is needed.
//
// Same browser as the Cloudflare solver — `GuardedWebView`: native UA so
// sec-ch-ua client-hints match, cookies + DOM storage on, and no pop-ups
// or downloads from the site's ad scripts. The difference is the trigger: there's no single
// cookie to wait for, so the user signals completion with the Done button
// and we snapshot the whole session.
//
// `openSiteWebView` is the platform-aware entry point: an in-app WebView
// on Android/iOS/macOS/Windows (where flutter_inappwebview has a native
// impl), and an external-browser open elsewhere (Linux/web), where the app
// can't read the browser's cookies back.

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/network/network_providers.dart';
import '../../../core/theme/spacing.dart';
import '../../../core/utils/logger.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../widgets/adaptive/adaptive.dart';
import '../../../widgets/app_toast.dart';
import 'guarded_web_view.dart';
import 'webview_cookies.dart';

/// Opens [url] for an interactive sign-in and returns `true` if a session
/// (cookies) was captured. On platforms without an in-app WebView
/// (Linux/web) it opens the system browser and returns `null` — the app
/// can't read those cookies back, so the caller should tell the user.
Future<bool?> openSiteWebView(BuildContext context, Uri url) {
  final inAppSupported =
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS ||
          defaultTargetPlatform == TargetPlatform.macOS ||
          defaultTargetPlatform == TargetPlatform.windows);
  if (!inAppSupported) {
    launchUrl(url, mode: LaunchMode.externalApplication);
    return Future<bool?>.value(null);
  }
  return Navigator.of(context).push<bool>(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => SiteWebViewScreen(url: url),
    ),
  );
}

class SiteWebViewScreen extends ConsumerStatefulWidget {
  const SiteWebViewScreen({super.key, required this.url});

  final Uri url;

  @override
  ConsumerState<SiteWebViewScreen> createState() => _SiteWebViewScreenState();
}

class _SiteWebViewScreenState extends ConsumerState<SiteWebViewScreen> {
  InAppWebViewController? _controller;
  double _progress = 0;
  bool _saving = false;

  /// Snapshots every cookie the host set during the session into the
  /// shared jar, pins the matching UA, and closes. Triggered by the user
  /// tapping Done after they've signed in.
  Future<void> _captureAndClose() async {
    if (_saving) return;
    setState(() => _saving = true);
    final t = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.maybeOf(context);
    try {
      await _capture();
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      // Without this a failed save left the spinner over the page for good.
      log.w('[webview] saving the sign-in failed: $e');
      messenger?.showErrorToast(t.webViewSaveFailed);
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _capture() async {
    final cookies = await readSiteCookies(_controller, widget.url);
    String ua = '';
    final controller = _controller;
    if (controller != null) {
      try {
        final r = await controller.evaluateJavascript(
          source: 'navigator.userAgent',
        );
        ua = r?.toString() ?? '';
      } catch (_) {
        // UA read failed — import the cookies anyway; they still help.
      }
    }
    final service = await ref.read(cloudflareCookieServiceProvider.future);
    await service.importCookies(
      url: widget.url,
      cookies: cookies,
      userAgent: ua,
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.url.host),
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: () => Navigator.of(context).pop(false),
        ),
        actions: [
          TextButton(
            onPressed: _saving ? null : _captureAndClose,
            child: Text(t.webViewDone),
          ),
        ],
        bottom: _progress < 1.0
            ? PreferredSize(
                preferredSize: const Size.fromHeight(2),
                child: LinearProgressIndicator(value: _progress, minHeight: 2),
              )
            : null,
      ),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            color: scheme.surfaceContainerHigh,
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.lg,
              vertical: AppSpacing.sm,
            ),
            child: Text(
              t.webViewSignInHint,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
            ),
          ),
          Expanded(
            child: Stack(
              children: [
                GuardedWebView(
                  url: widget.url,
                  onWebViewCreated: (controller) => _controller = controller,
                  onProgressChanged: (controller, progress) {
                    if (mounted) setState(() => _progress = progress / 100);
                  },
                ),
                if (_saving)
                  ColoredBox(
                    color: scheme.surface.withValues(alpha: 0.85),
                    child: const Center(child: AdaptiveProgressIndicator()),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
