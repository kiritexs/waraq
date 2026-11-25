// Cloudflare solve flow — universal cookie-paste (v1, all platforms).
//
// Pushed by [solveCloudflare] when a screen hits a CloudflareException.
// The user opens the failing URL in their own browser, solves the
// challenge, copies the `cf_clearance` cookie + their User-Agent from
// DevTools, and pastes both. We persist them (cookie → jar, UA → pinned
// store) and pop `true` so the caller retries its fetch.
//
// (Mobile slice 2 will add a hidden-WebView path that auto-extracts
// these and skips the manual paste — same persistence underneath.)
//
// A full route, not the responsive sheet: there are two text fields +
// a soft keyboard + scrolling instructions, which the height-capped
// sheet handles poorly.

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/network/cloudflare/cloudflare_cookie_service.dart';
import '../../../core/network/network_providers.dart';
import '../../../core/settings/app_settings_service.dart';
import '../../../core/theme/spacing.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../widgets/adaptive/adaptive.dart';
import '../../../widgets/app_snack_bar.dart';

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

  /// Seed the UA field once with the app's effective User-Agent so the
  /// user usually only needs to paste the cf_clearance cookie. They can
  /// still edit it if they solved in a browser with a different UA.
  bool _uaSeeded = false;

  @override
  void dispose() {
    _clearanceController.dispose();
    _uaController.dispose();
    super.dispose();
  }

  bool get _fieldsFilled =>
      _clearanceController.text.trim().isNotEmpty &&
      _uaController.text.trim().isNotEmpty;

  Future<void> _openInBrowser() async {
    final t = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.maybeOf(context);
    try {
      final ok = await launchUrl(
        widget.url,
        mode: LaunchMode.externalApplication,
      );
      if (!ok && mounted) {
        messenger?.showErrorSnackBar(
          SnackBar(content: Text(t.cloudflareCouldNotOpen)),
        );
      }
    } catch (_) {
      if (mounted) {
        messenger?.showErrorSnackBar(
          SnackBar(content: Text(t.cloudflareCouldNotOpen)),
        );
      }
    }
  }

  Future<CloudflareCookieService?> _applyClearance() async {
    final service = await ref.read(cloudflareCookieServiceProvider.future);
    await service.applyClearance(
      url: widget.url,
      cfClearance: _clearanceController.text,
      userAgent: _uaController.text,
    );
    return service;
  }

  Future<void> _test() async {
    if (!_fieldsFilled) {
      _snack(AppLocalizations.of(context).cloudflareMissingFields);
      return;
    }
    setState(() => _busy = true);
    try {
      final service = await _applyClearance();
      final result = await service!.testConnection(widget.url);
      if (!mounted) return;
      setState(() => _lastTest = result);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _saveAndRetry() async {
    if (!_fieldsFilled) {
      _snack(AppLocalizations.of(context).cloudflareMissingFields);
      return;
    }
    setState(() => _busy = true);
    try {
      await _applyClearance();
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _snack(String message) {
    ScaffoldMessenger.maybeOf(
      context,
    )?.showErrorSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    // Pre-fill the UA field with the app's effective User-Agent (the one
    // Dio actually sends). The user can overwrite it if they solved in a
    // browser with a different UA — the cf_clearance must match whatever
    // ends up here.
    final effectiveUa = ref.watch(userAgentProvider).valueOrNull;
    if (!_uaSeeded && effectiveUa != null) {
      _uaController.text = effectiveUa;
      _uaSeeded = true;
    }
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
                border: const OutlineInputBorder(),
                isDense: true,
              ),
              maxLines: 2,
              minLines: 1,
              onChanged: (_) => setState(() => _lastTest = null),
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
