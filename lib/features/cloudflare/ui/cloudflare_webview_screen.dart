// Mobile Cloudflare solve — in-app WebView auto-extraction (slice 2).
//
// On Android/iOS we don't make the user copy-paste from DevTools (the
// desktop flow). Instead we load the challenged URL in an in-app
// WebView: the user completes the check (often automatic — a brief
// flash; sometimes interactive — a Turnstile checkbox), and as soon as
// Cloudflare issues the `cf_clearance` cookie we extract it + the
// WebView's User-Agent and hand both to the SAME
// `CloudflareCookieService.applyClearance` the desktop paste flow uses.
//
// Critical detail: do NOT override the WebView's User-Agent. Android
// WebView emits the matching high-entropy `sec-ch-ua` Client-Hints (which
// Cloudflare cross-checks) ONLY when the app uses the DEFAULT UA. Any
// custom UA string → the UA claims one Chrome version while the
// Client-Hints go missing / disagree, and CF flags that mismatch as a bot,
// serving the hard "Sorry, you have been blocked" page (NOT a solvable
// challenge). Confirmed: flutter_inappwebview #2586 ("removing the
// userAgent setting resolves the issue"), AND on-device here — BOTH a
// hardcoded Chrome/126 and the device's own real Chrome/149 override got
// hard-blocked. So we set NO custom UA — keep the native UA + its
// consistent Client-Hints — then extract that native `navigator.userAgent`
// after the solve and pin `cf_clearance` to it for Dio (CF binds the
// cookie to the solving UA).
//
// This file imports `flutter_inappwebview`, which only has a native
// implementation on mobile (+ experimental desktop). The dispatcher in
// `cloudflare_solve.dart` only ever routes here on Android/iOS, so the
// WebView is never instantiated on a platform without the plugin.

import 'package:material_ui/material_ui.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/network_providers.dart';
import '../../../core/theme/spacing.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../widgets/adaptive/adaptive.dart';

class CloudflareWebViewScreen extends ConsumerStatefulWidget {
  const CloudflareWebViewScreen({super.key, required this.url});

  final Uri url;

  @override
  ConsumerState<CloudflareWebViewScreen> createState() =>
      _CloudflareWebViewScreenState();
}

class _CloudflareWebViewScreenState
    extends ConsumerState<CloudflareWebViewScreen> {
  /// Guards against re-entrant extraction — onLoadStop +
  /// onUpdateVisitedHistory can both fire for the same navigation.
  bool _done = false;

  /// True while we're persisting the extracted clearance (covers the
  /// WebView with a spinner so the user doesn't keep interacting).
  bool _applying = false;

  double _progress = 0;

  /// The `cf_clearance` already in the cookie store when this screen
  /// opened, if any.
  ///
  /// A clearance from an EARLIER solve survives in the WebView's cookie
  /// store, and success used to mean nothing more than "a cf_clearance
  /// exists". So on any site solved before, `onLoadStop` fired on the
  /// very first load, found the old cookie, declared the challenge
  /// passed and popped — the page appeared to open and instantly return.
  /// The stale cookie was then re-applied, the retry hit the same
  /// challenge, and nothing had changed.
  ///
  /// Captured before the first load and compared against, so only a
  /// clearance this session actually EARNED counts.
  String? _priorClearance;
  bool _priorRead = false;

  Future<String?> _readClearance() async {
    final cookies = await CookieManager.instance().getCookies(
      url: WebUri(widget.url.toString()),
    );
    for (final c in cookies) {
      if (c.name == 'cf_clearance') {
        final v = c.value?.toString() ?? '';
        return v.isEmpty ? null : v;
      }
    }
    return null;
  }

  Future<void> _maybeExtract(InAppWebViewController controller) async {
    if (_done) return;
    // First callback for this screen: whatever is here now predates it.
    if (!_priorRead) {
      _priorRead = true;
      _priorClearance = await _readClearance();
      if (_done || !mounted) return;
    }
    final WebUri webUri = WebUri(widget.url.toString());
    final cookies = await CookieManager.instance().getCookies(url: webUri);
    Cookie? clearance;
    for (final c in cookies) {
      if (c.name == 'cf_clearance') {
        clearance = c;
        break;
      }
    }
    final value = clearance?.value?.toString() ?? '';
    if (value.isEmpty) return; // challenge not yet passed
    // Unchanged from what was already stored → this is the OLD
    // clearance, not a solve. Staying put lets the user actually work
    // through the challenge; Cloudflare replaces the cookie on success
    // and the next callback sees a different value.
    if (value == _priorClearance) return;

    // Re-check the guard AFTER the async cookie read: onLoadStop AND
    // onUpdateVisitedHistory can both fire for the same navigation, both
    // pass the entry guard before either awaits, and both find the
    // cookie. Without this second check both would `pop(true)` — a
    // double-pop that tears down the route underneath the solve flow.
    if (_done) return;

    // cf_clearance present → challenge solved. Grab the matching UA.
    _done = true;
    if (mounted) setState(() => _applying = true);
    String ua = '';
    try {
      final result = await controller.evaluateJavascript(
        source: 'navigator.userAgent',
      );
      ua = result?.toString() ?? '';
    } catch (_) {
      // UA extraction failed — apply with an empty UA rather than
      // abandon; the cookie alone still helps, and the desktop paste
      // flow remains as a fallback if CF re-challenges.
    }

    final service = await ref.read(cloudflareCookieServiceProvider.future);
    await service.applyClearance(
      url: widget.url,
      cfClearance: value,
      userAgent: ua,
    );
    if (!mounted) return;
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: Text(t.cloudflareTitle),
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: () => Navigator.of(context).pop(false),
        ),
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
              t.cloudflareWebViewHint,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
            ),
          ),
          Expanded(
            child: Stack(
              children: [
                InAppWebView(
                  initialUrlRequest: URLRequest(
                    url: WebUri(widget.url.toString()),
                  ),
                  initialSettings: InAppWebViewSettings(
                    // Cloudflare's "Just a moment" challenge needs JS +
                    // cookies + DOM storage to run the challenge-platform
                    // and SET the cf_clearance cookie. With any of these off
                    // it loops ("Enable JavaScript and cookies"). The
                    // Android System-WebView defaults third-party cookies
                    // OFF — and CF sets cookies cross-frame — so enable them.
                    javaScriptEnabled: true,
                    thirdPartyCookiesEnabled: true, // Android — CF needs it
                    sharedCookiesEnabled: true, // iOS — share the cookie store
                    domStorageEnabled: true, // challenge-platform storage
                    databaseEnabled: true,
                    cacheEnabled: true,
                    // NB: intentionally NO `userAgent:` override. Setting one
                    // (tried on-device: Chrome/126 AND the real Chrome/149)
                    // suppresses the sec-ch-ua Client-Hints, and CF hard-
                    // blocks the mismatch. The native UA keeps them
                    // consistent; we extract it post-solve and pin it for
                    // Dio. See the file header.
                    clearCache: false,
                    incognito: false,
                  ),
                  onProgressChanged: (controller, progress) {
                    if (mounted) setState(() => _progress = progress / 100);
                  },
                  onLoadStop: (controller, url) => _maybeExtract(controller),
                  onUpdateVisitedHistory: (controller, url, isReload) =>
                      _maybeExtract(controller),
                ),
                if (_applying)
                  ColoredBox(
                    color: scheme.surface.withValues(alpha: 0.85),
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          AdaptiveProgressIndicator(),
                          const SizedBox(height: AppSpacing.md),
                          Text(t.cloudflareApplying),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
