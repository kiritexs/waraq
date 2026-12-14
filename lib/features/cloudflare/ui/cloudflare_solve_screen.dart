// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Cloudflare solve flow — universal cookie-paste (v1, all platforms).
//
// Pushed by [solveCloudflare] when a screen hits a CloudflareException.
// The user opens the failing URL in their own browser, solves the
// challenge, copies the `cf_clearance` cookie + their User-Agent from
// DevTools, and pastes both. We persist them (cookie → jar, UA → pinned
// store) and pop `true` so the caller retries its fetch.
//
// The fallback when the in-app browser can't pass the check (see
// `cloudflare_solve.dart`). The User-Agent fills itself from the browser
// the site was opened in (`BrowserUserAgentCapture`), so only the cookie
// is pasted.
//
// A full route, not the responsive sheet: there are two text fields +
// a soft keyboard + scrolling instructions, which the height-capped
// sheet handles poorly.

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/network/cloudflare/browser_user_agent_capture.dart';
import '../../../core/network/cloudflare/cloudflare_cookie_service.dart';
import '../../../core/network/network_providers.dart';
import '../../../core/network/user_agent.dart';
import '../../../core/settings/app_settings_service.dart';
import '../../../core/theme/spacing.dart';
import '../../../core/utils/logger.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../widgets/adaptive/adaptive.dart';
import '../../../widgets/app_toast.dart';

// The platform-aware entry point lives in `cloudflare_solve.dart` — it
// routes here (cookie-paste) on desktop/web and to the WebView on
// mobile. This file is just the cookie-paste screen.

class CloudflareSolveScreen extends ConsumerStatefulWidget {
  const CloudflareSolveScreen({super.key, required this.url});

  final Uri url;

  @override
  ConsumerState<CloudflareSolveScreen> createState() =>
      _CloudflareSolveScreenState();
}

class _CloudflareSolveScreenState extends ConsumerState<CloudflareSolveScreen> {
  final _clearanceController = TextEditingController();
  final _uaController = TextEditingController();
  bool _busy = false;
  CloudflareTestResult? _lastTest;

  /// The one-time local address "Open in browser" goes through, so the
  /// browser's own User-Agent fills its field (see
  /// `BrowserUserAgentCapture`).
  BrowserUserAgentCapture? _capture;

  /// The User-Agent field was filled from the browser, not typed.
  bool _uaFromBrowser = false;

  @override
  void dispose() {
    unawaited(_capture?.close());
    _clearanceController.dispose();
    _uaController.dispose();
    super.dispose();
  }

  /// Only the cookie is required: an empty User-Agent field means the
  /// app's own (Settings → Advanced → Default User-Agent).
  bool get _fieldsFilled => _clearanceController.text.trim().isNotEmpty;

  /// Opens the site in the user's browser — through a one-time local
  /// address that hands back the browser's User-Agent on the way, so the
  /// user only copies the cookie. Straight to the site if that address
  /// cannot be set up.
  Future<void> _openInBrowser() async {
    final t = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.maybeOf(context);
    Uri open = widget.url;
    try {
      unawaited(_capture?.close());
      final capture = await BrowserUserAgentCapture.start(widget.url);
      _capture = capture;
      open = capture.address;
      unawaited(
        capture.userAgent.then((ua) {
          if (!mounted || ua == null) return;
          setState(() {
            _uaController.text = ua;
            _uaFromBrowser = true;
            _lastTest = null;
          });
        }),
      );
    } catch (_) {
      // No local address (a locked-down machine): open the site itself;
      // the user can still paste the User-Agent.
      open = widget.url;
    }
    try {
      final ok = await launchUrl(open, mode: LaunchMode.externalApplication);
      if (!ok && mounted) {
        messenger?.showErrorToast(t.cloudflareCouldNotOpen);
      }
    } catch (_) {
      if (mounted) {
        messenger?.showErrorToast(t.cloudflareCouldNotOpen);
      }
    }
  }

  Future<CloudflareCookieService?> _applyClearance() async {
    final service = await ref.read(cloudflareCookieServiceProvider.future);
    final typed = _uaController.text.trim();
    // Empty: the app's User-Agent — the one every source request already
    // sends. It only works if it matches the browser that earned the
    // cookie; "Test connection" says whether it does.
    final ua = typed.isNotEmpty
        ? typed
        : await ref.read(appSettingsServiceProvider).getUserAgent();
    await service.applyClearance(
      url: widget.url,
      cfClearance: cleanClearanceInput(_clearanceController.text),
      userAgent: ua,
    );
    return service;
  }

  /// Applies, then checks the app's own request gets through. A clearance
  /// it is refused with is not kept pinned: the pin would override the
  /// plugin's User-Agent for nothing.
  Future<CloudflareTestResult?> _applyAndTest() async {
    final t = AppLocalizations.of(context);
    final CloudflareCookieService service;
    try {
      service = (await _applyClearance())!;
    } on FormatException {
      // A cookie value Dart refuses (a stray quote, a space): say so
      // rather than fail silently.
      _snack(t.cloudflareBadCookie);
      return null;
    } on ArgumentError {
      _snack(t.cloudflareBadCookie);
      return null;
    }
    try {
      final result = await service.testConnection(widget.url);
      if (result == CloudflareTestResult.stillChallenged) {
        await service.forgetPin(widget.url);
      }
      return result;
    } catch (e) {
      log.w('[cf] testing the clearance failed: $e');
      _snack(t.cloudflareTestNetworkError);
      return null;
    }
  }

  Future<void> _test() async {
    if (!_fieldsFilled) {
      _snack(AppLocalizations.of(context).cloudflareMissingFields);
      return;
    }
    setState(() => _busy = true);
    try {
      final result = await _applyAndTest();
      if (!mounted) return;
      setState(() => _lastTest = result);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Saves and closes — once the app's own request is let through. On a
  /// refusal the screen stays, showing the test's answer, instead of
  /// closing into the same Cloudflare error.
  Future<void> _saveAndRetry() async {
    if (!_fieldsFilled) {
      _snack(AppLocalizations.of(context).cloudflareMissingFields);
      return;
    }
    setState(() => _busy = true);
    try {
      final result = await _applyAndTest();
      if (!mounted || result == null) return;
      if (result == CloudflareTestResult.stillChallenged) {
        setState(() => _lastTest = result);
        return;
      }
      Navigator.of(context).pop(true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _snack(String message) {
    // Called after awaits: the screen may have closed meanwhile.
    if (!mounted) return;
    ScaffoldMessenger.maybeOf(context)?.showErrorToast(message);
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    // The User-Agent field starts EMPTY and fills from the browser itself
    // when the site is opened with the button. A cf_clearance only works
    // with the browser that earned it — always the user's own browser
    // here — so the app's own UA, pre-filled, was wrong for nearly
    // everyone and led straight to "still challenged".
    return Scaffold(
      appBar: AppBar(title: Text(t.cloudflareTitle)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          children: [
            Text(
              t.cloudflareBody,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: AppSpacing.md),
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: AppSpacing.sm,
              ),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHigh,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                widget.url.host,
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            FilledButton.tonalIcon(
              onPressed: _busy ? null : _openInBrowser,
              icon: const Icon(Icons.open_in_browser),
              label: Text(t.cloudflareOpenInBrowser),
            ),
            const SizedBox(height: AppSpacing.lg),
            _Step(text: t.cloudflareStep1),
            _Step(text: t.cloudflareStep2),
            _Step(text: t.cloudflareStep3),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: _clearanceController,
              decoration: InputDecoration(
                labelText: t.cloudflareClearanceLabel,
                border: const OutlineInputBorder(),
                isDense: true,
              ),
              maxLines: 2,
              minLines: 1,
              onChanged: (_) => setState(() => _lastTest = null),
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: _uaController,
              decoration: InputDecoration(
                labelText: t.cloudflareUserAgentLabel,
                hintText: t.cloudflareUserAgentHint,
                helperText: _uaFromBrowser
                    ? t.cloudflareUserAgentFromBrowser
                    : t.cloudflareUserAgentEmptyHelper,
                helperMaxLines: 3,
                border: const OutlineInputBorder(),
                isDense: true,
              ),
              maxLines: 2,
              minLines: 1,
              onChanged: (_) => setState(() {
                _lastTest = null;
                _uaFromBrowser = false;
              }),
            ),
            if (_lastTest != null) ...[
              const SizedBox(height: AppSpacing.md),
              _TestResultBanner(result: _lastTest!),
            ],
            const SizedBox(height: AppSpacing.lg),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: _busy ? null : _test,
                    child: _busy
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: AdaptiveProgressIndicator(),
                          )
                        : Text(t.cloudflareTest),
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: FilledButton(
                    onPressed: _busy ? null : _saveAndRetry,
                    child: Text(t.cloudflareApply),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Text(
        text,
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

class _TestResultBanner extends StatelessWidget {
  const _TestResultBanner({required this.result});

  final CloudflareTestResult result;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final (icon, color, message) = switch (result) {
      CloudflareTestResult.success => (
        Icons.check_circle_outline,
        scheme.primary,
        t.cloudflareTestSuccess,
      ),
      CloudflareTestResult.stillChallenged => (
        Icons.error_outline,
        scheme.error,
        t.cloudflareTestStillChallenged,
      ),
      CloudflareTestResult.networkError => (
        Icons.cloud_off_outlined,
        scheme.onSurfaceVariant,
        t.cloudflareTestNetworkError,
      ),
    };
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: color, size: 20),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Text(
            message,
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: color),
          ),
        ),
      ],
    );
  }
}

/// The cookie's value from what the user pasted: DevTools copies vary —
/// `cf_clearance=abc…`, `abc…; path=/; domain=…`, wrapped in quotes.
String cleanClearanceInput(String raw) {
  var v = raw.trim();
  final eq = v.toLowerCase().indexOf('cf_clearance=');
  if (eq >= 0) v = v.substring(eq + 'cf_clearance='.length);
  final semi = v.indexOf(';');
  if (semi >= 0) v = v.substring(0, semi);
  return stripSurroundingQuotes(v.trim());
}
