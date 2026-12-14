// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// In-app Cloudflare solve — WebView auto-extraction (mobile and desktop).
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
// This file imports `flutter_inappwebview`, which has native
// implementations on Android, iOS, macOS and Windows; the dispatcher in
// `cloudflare_solve.dart` only routes here on those. On desktop the screen
// also offers the manual solve in the user's own browser, for sites that
// refuse an embedded browser.

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/cloudflare/cloudflare_cookie_service.dart';
import '../../../core/network/network_providers.dart';
import '../../../core/theme/spacing.dart';
import '../../../core/utils/logger.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../widgets/adaptive/adaptive.dart';
import '../../webview/ui/guarded_web_view.dart';
import '../../webview/ui/webview_cookies.dart';

/// What the in-app solve screen pops with besides `true` (passed) and
/// `false` / null (closed): the user chose to pass the check in their own
/// browser instead, and the dispatcher opens the manual screen.
enum CloudflareWebViewExit { solveInBrowser }

class CloudflareWebViewScreen extends ConsumerStatefulWidget {
  const CloudflareWebViewScreen({
    super.key,
    required this.url,
    this.offerBrowser = false,
  });

  final Uri url;

  /// Desktop: offer "Solve in your browser instead" (the manual,
  /// paste-the-cookie screen) for when the in-app browser can't pass.
  final bool offerBrowser;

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

  /// Cloudflare refused the in-app browser outright ("Sorry, you have been
  /// blocked") — no check to pass here; the user's browser is the way.
  bool _blocked = false;

  /// The site's own page loaded here with no check and no clearance (a
  /// real browser engine, e.g. Edge's on Windows, is let through while the
  /// app's own requests are still challenged): there is nothing to pass
  /// and no cookie to collect, so the screen says so instead of waiting.
  bool _noCheck = false;
  int _siteWithoutClearance = 0;

  /// Looks in a row at the site's finished page with a clearance: one
  /// look can land between a check passing and the page underneath it.
  int _siteStreak = 0;

  /// A clearance the app's own requests were refused with: deleted from
  /// the browser once so the site hands out a fresh one, and never applied
  /// again.
  String? _rejected;

  /// Refused twice — the site lets this browser in but not the app.
  bool _refused = false;

  /// What the last look saw, shown once the screen has waited a while —
  /// so a screen that never closes says why (page never ready? no pass
  /// found? cookies unreadable?) instead of just waiting.
  int _looks = 0;
  CloudflarePageState? _lastPage;
  bool? _lastPassFound;
  String? _lastError;

  /// No single call may hold the checks up: they run one at a time, and a
  /// cookie read that never answered once froze them all.
  static const Duration _kCallLimit = Duration(seconds: 6);

  /// Looks again every [_kRecheck] while the screen is open: a check that
  /// passes by script (Turnstile, a replaced history entry) may never
  /// report a finished load, and the screen would wait forever.
  Timer? _recheck;
  static const Duration _kRecheck = Duration(milliseconds: 1500);
  bool _checking = false;

  @override
  void dispose() {
    _recheck?.cancel();
    super.dispose();
  }

  void _startRechecking(InAppWebViewController controller) {
    _recheck?.cancel();
    _recheck = Timer.periodic(_kRecheck, (_) => _maybeExtract(controller));
  }

  Future<String?> _readClearance(InAppWebViewController controller) async {
    for (final c in await readSiteCookies(controller, widget.url)) {
      if (c.name == 'cf_clearance' && c.value.isNotEmpty) return c.value;
    }
    return null;
  }

  /// Passed = a `cf_clearance` cookie AND the site's own page on screen —
  /// not Cloudflare's check page, not its block page.
  ///
  /// The page matters because a clearance from an EARLIER solve survives in
  /// the WebView's cookie store: "a cookie exists" alone declared the check
  /// passed on the first load, while the check page was still showing, and
  /// re-applied the stale cookie. The version before this compared the
  /// cookie with the one seen at the first finished load instead — but on
  /// Windows the check often passes BEFORE that first load is reported, so
  /// the fresh clearance was taken for the old one and the screen never
  /// closed, even with the browser data cleared.
  Future<void> _maybeExtract(InAppWebViewController controller) async {
    if (_done || _checking || _refused) return;
    _checking = true;
    try {
      final value = await _readClearance(controller).timeout(_kCallLimit) ?? '';
      if (_done || !mounted) return;
      final page = cloudflarePageStateFrom(
        await controller
            .evaluateJavascript(source: kCloudflarePageStateJs)
            .timeout(_kCallLimit),
      );
      if (!mounted || _done) return;
      setState(() {
        _looks++;
        _lastPage = page;
        _lastPassFound = value.isNotEmpty && value != _rejected;
        _lastError = null;
      });
      if (page == CloudflarePageState.blocked) {
        _siteStreak = 0;
        if (!_blocked) setState(() => _blocked = true);
        return;
      }
      if (page != CloudflarePageState.site) {
        // Loading, or the check page: whatever was said before no longer
        // holds.
        _siteStreak = 0;
        _siteWithoutClearance = 0;
        if (_noCheck || _blocked) {
          setState(() => _noCheck = _blocked = false);
        }
        return;
      }
      if (value.isEmpty || value == _rejected) {
        // Two looks in a row (~3 s) of the real page and nothing new: no
        // check was asked for — or the one refused clearance is all the
        // site gives this browser.
        if (++_siteWithoutClearance >= 2) {
          if (_rejected != null && !_refused) {
            setState(() => _refused = true);
          } else if (_rejected == null && !_noCheck) {
            setState(() => _noCheck = true);
          }
        }
        return;
      }
      if (++_siteStreak < 2) return;
      await _apply(controller, value);
    } catch (e) {
      // A page mid-navigation can refuse script; the next look retries.
      // Logged and shown, not swallowed: a read that ALWAYS fails here is
      // exactly what kept this screen open forever on Windows.
      log.w('[cloudflare] solve check failed: $e');
      if (mounted) {
        setState(() {
          _looks++;
          _lastError = '$e';
        });
      }
    } finally {
      _checking = false;
    }
  }

  /// Saves the clearance, then checks the app's own request is let through
  /// before closing. A clearance the app is refused with used to close the
  /// screen anyway: the source failed again, Solve "passed" again at once
  /// with the same cookie, and round it went. Refused once, the browser's
  /// clearance is deleted and the page reloaded for a fresh one; refused
  /// again, the screen says so and stays.
  Future<void> _apply(InAppWebViewController controller, String value) async {
    // onLoadStop, onUpdateVisitedHistory and the timer can all land on
    // the same moment; only the first gets here.
    if (_done) return;
    _done = true;
    _recheck?.cancel();
    if (mounted) setState(() => _applying = true);
    try {
      String ua = '';
      try {
        final result = await controller.evaluateJavascript(
          source: 'navigator.userAgent',
        );
        ua = result?.toString() ?? '';
      } catch (_) {
        // UA read failed — apply with an empty one; the store then keeps
        // the request's own User-Agent.
      }
      final service = await ref.read(cloudflareCookieServiceProvider.future);
      await service.applyClearance(
        url: widget.url,
        cfClearance: value,
        userAgent: ua,
      );
      final test = await service.testConnection(widget.url);
      if (!mounted) return;
      // Through, or no answer at all (offline): the caller's retry decides.
      if (test != CloudflareTestResult.stillChallenged) {
        Navigator.of(context).pop(true);
        return;
      }
      await service.forgetPin(widget.url);
      if (_rejected == null) {
        _rejected = value;
        await deleteSiteCookie(controller, widget.url, 'cf_clearance');
        if (!mounted) return;
        _siteStreak = 0;
        _siteWithoutClearance = 0;
        setState(() => _applying = false);
        _done = false;
        _startRechecking(controller);
        await controller.reload();
      } else {
        setState(() {
          _applying = false;
          _refused = true;
        });
      }
    } catch (e) {
      log.w('[cloudflare] applying the clearance failed: $e');
      if (!mounted) return;
      setState(() => _applying = false);
      _done = false;
      _startRechecking(controller);
    }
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
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    _blocked
                        ? t.cloudflareWebViewBlocked
                        : _refused
                        ? t.cloudflareWebViewRefused
                        : _noCheck
                        ? t.cloudflareWebViewNoCheck
                        : t.cloudflareWebViewHint,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: _blocked || _noCheck || _refused
                          ? scheme.error
                          : scheme.onSurfaceVariant,
                    ),
                  ),
                ),
                if (widget.offerBrowser) ...[
                  const SizedBox(width: AppSpacing.sm),
                  TextButton.icon(
                    onPressed: _applying
                        ? null
                        : () => Navigator.of(
                            context,
                          ).pop(CloudflareWebViewExit.solveInBrowser),
                    icon: const Icon(Icons.open_in_browser, size: 18),
                    label: Text(t.cloudflareSolveInBrowser),
                  ),
                ],
              ],
            ),
          ),
          if (_looks >= 6 && !_applying && !_blocked && !_refused)
            _CheckStatus(
              page: _lastPage,
              passFound: _lastPassFound,
              error: _lastError,
            ),
          Expanded(
            child: Stack(
              children: [
                // Settings (JS, cookies, DOM storage, the native UA) and
                // the pop-up/download guard: see `GuardedWebView`.
                GuardedWebView(
                  url: widget.url,
                  onProgressChanged: (controller, progress) {
                    if (mounted) setState(() => _progress = progress / 100);
                  },
                  onWebViewCreated: _startRechecking,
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

/// What the solve screen last saw, in a line under its hint.
class _CheckStatus extends StatelessWidget {
  const _CheckStatus({
    required this.page,
    required this.passFound,
    required this.error,
  });

  final CloudflarePageState? page;
  final bool? passFound;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final text = error != null
        ? t.cloudflareCheckError(error!)
        : [
            switch (page) {
              CloudflarePageState.site => t.cloudflareCheckSite,
              CloudflarePageState.challenge => t.cloudflareCheckChallenge,
              _ => t.cloudflareCheckLoading,
            },
            passFound == true ? t.cloudflareCheckPass : t.cloudflareCheckNoPass,
          ].join(' · ');
    return Container(
      width: double.infinity,
      color: scheme.surfaceContainerHigh,
      padding: const EdgeInsetsDirectional.fromSTEB(
        AppSpacing.lg,
        0,
        AppSpacing.lg,
        AppSpacing.sm,
      ),
      child: Text(
        text,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: Theme.of(
          context,
        ).textTheme.labelSmall?.copyWith(color: scheme.onSurfaceVariant),
      ),
    );
  }
}

/// What the in-app browser is showing, from Cloudflare's point of view.
enum CloudflarePageState { loading, challenge, blocked, site }

/// Classifies the loaded page. Read from the DOM, not the title: Cloudflare
/// translates "Just a moment…" into the browser's language.
///
/// - `loading` until the document is PARSED on a real http(s) page — the
///   view's first blank page, or a check page not yet read to the end,
///   otherwise looked like "the site" and let an old clearance be applied.
///   Parsed, not complete: the check marks itself in its HTML
///   (`_cf_chl_opt`), and an ad-heavy site (Royal Road) never finishes
///   loading — waiting for `complete` kept the screen open for good;
/// - `challenge`: the check page defines `window._cf_chl_opt` AND came
///   with an error status (`performance` navigation `responseStatus`
///   403/503). The markers alone were not enough: Royal Road's real page,
///   served 200, carried one too, and the screen kept saying "the check is
///   showing" over the site with the pass already found;
/// - `blocked`: Cloudflare's error page (`#cf-error-details`) saying the
///   visitor is blocked — not its "origin is down" page, which uses the
///   same layout.
const String kCloudflarePageStateJs = """
(function () {
  if (document.readyState === 'loading' || !/^https?:/.test(location.href)) {
    return 'loading';
  }
  var text = ((document.body && document.body.innerText) || '') + ' ' + document.title;
  text = text.toLowerCase();
  if (document.querySelector('#cf-error-details, .cf-error-overview') &&
      /you have been blocked|access denied|error 10(0[5-9]|1[0-9]|20)/.test(text)) {
    return 'blocked';
  }
  var marked = typeof window._cf_chl_opt !== 'undefined' ||
      document.querySelector('#challenge-form, #challenge-stage, #challenge-running');
  var nav = performance.getEntriesByType('navigation')[0];
  var status = nav && nav.responseStatus;
  // The check page always comes with an error status (403/503); the
  // site's own page with 200. No status (an old engine) -> markers alone.
  if (marked && (!status || status >= 400)) return 'challenge';
  return 'site';
})()
""";

/// [kCloudflarePageStateJs]'s answer as a [CloudflarePageState]; anything
/// unexpected counts as still loading (wait, rather than apply a clearance
/// too early).
CloudflarePageState cloudflarePageStateFrom(Object? raw) =>
    switch (raw?.toString().replaceAll('"', '').trim()) {
      'site' => CloudflarePageState.site,
      'blocked' => CloudflarePageState.blocked,
      'challenge' => CloudflarePageState.challenge,
      _ => CloudflarePageState.loading,
    };
