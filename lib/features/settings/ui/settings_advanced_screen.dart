// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Settings → Advanced — user-configurable default User-Agent.
//
// The UA is sent with every source/plugin request (see
// `UserAgentInterceptor`). Some sources — especially behind Cloudflare —
// only respond to a real browser's UA, so this is the Mihon-style escape
// hatch: paste your phone/desktop browser's User-Agent. Empty = the
// built-in default. A Cloudflare per-host solved UA still overrides this
// for that host (the cf_clearance cookie is bound to it).

import 'dart:async';

import 'package:flutter_cache_manager/flutter_cache_manager.dart'
    show DefaultCacheManager;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/format_bytes.dart';
import '../../webview/data/web_view_profile.dart';
import '../../../core/database/database_provider.dart';
import '../../../core/network/guarded_image_cache.dart';
import '../../../core/network/network_providers.dart';
import '../../../core/network/user_agent.dart';
import '../../../core/storage/cache_maintenance.dart';
import '../../../core/plugins/plugin_trust_service.dart';
import '../../../core/settings/app_settings_service.dart';
import '../../../core/theme/spacing.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../core/storage/database_cleanup.dart';
import '../../onboarding/data/onboarding_service.dart';
import '../../plugin_repos/data/plugin_icon_image_cache.dart';
import '../../../widgets/app_panel.dart';
import '../../../widgets/app_sheet/app_sheets.dart';
import '../../../core/utils/logger.dart';
import '../../../widgets/app_toast.dart';
import '../../../widgets/content_width.dart';

class SettingsAdvancedScreen extends ConsumerStatefulWidget {
  const SettingsAdvancedScreen({super.key});

  @override
  ConsumerState<SettingsAdvancedScreen> createState() =>
      _SettingsAdvancedScreenState();
}

class _SettingsAdvancedScreenState
    extends ConsumerState<SettingsAdvancedScreen> {
  final _controller = TextEditingController();

  /// The field is seeded once from the persisted value (which resolves
  /// asynchronously). After that the user owns the text — we don't clobber
  /// their in-progress edit on every stream tick.
  bool _seeded = false;

  /// A revoke in flight. A second tap would snapshot the already-revoked
  /// records, and its Undo would restore "revoked".
  bool _revoking = false;

  /// How much the in-app browser keeps on Windows; null elsewhere or until
  /// measured. Shown on "Clear browser data" so the clear is visible.
  int? _browserBytes;

  @override
  void initState() {
    super.initState();
    _measureBrowserData();
  }

  Future<void> _measureBrowserData() async {
    final bytes = await webViewProfileSize();
    if (mounted) setState(() => _browserBytes = bytes);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final t = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.maybeOf(context);
    await ref.read(appSettingsServiceProvider).setUserAgent(_controller.text);
    if (!mounted) return;
    FocusScope.of(context).unfocus();
    // An info toast (not the error one) — this is a confirmation.
    messenger?.showInfoToast(t.settingsUserAgentSaved);
  }

  Future<void> _reset() async {
    await ref.read(appSettingsServiceProvider).setUserAgent(null);
    if (!mounted) return;
    setState(() => _controller.text = defaultUserAgent);
    FocusScope.of(context).unfocus();
  }

  static const _pagePad = EdgeInsets.symmetric(horizontal: AppSpacing.lg);

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final effective = ref.watch(userAgentProvider).valueOrNull;
    if (!_seeded && effective != null) {
      _controller.text = effective;
      _seeded = true;
    }
    final current = _controller.text.trim();
    final isDefault = current.isEmpty || current == defaultUserAgent;
    return Scaffold(
      appBar: AppBar(title: Text(t.settingsAdvanced)),
      body: ContentGutter(
        maxWidth: ContentWidths.settings,
        builder: (context, gutter) => ListView(
          padding: (const EdgeInsets.only(
            bottom: AppSpacing.xl,
          )).add(EdgeInsets.symmetric(horizontal: gutter)),
          children: [
            AppSectionHeader(t.settingsUserAgentTitle),
            Padding(
              padding: _pagePad,
              child: Text(
                t.settingsUserAgentDescription,
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Padding(
              padding: _pagePad,
              child: TextField(
                controller: _controller,
                minLines: 2,
                maxLines: 5,
                keyboardType: TextInputType.multiline,
                decoration: InputDecoration(
                  labelText: t.cloudflareUserAgentLabel,
                  border: const OutlineInputBorder(),
                  isDense: true,
                ),
                // Rebuild so the Reset button enables/disables as the user edits.
                onChanged: (_) => setState(() {}),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Padding(
              padding: _pagePad,
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: isDefault ? null : _reset,
                      child: Text(t.settingsUserAgentReset),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: FilledButton(
                      onPressed: _save,
                      child: Text(t.settingsUserAgentSave),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: AppSpacing.xl),
            Padding(
              padding: _pagePad,
              child: AppPanel(
                children: [
                  AppListRow(
                    title: t.settingsRunSetupAgain,
                    subtitle: t.settingsRunSetupAgainSubtitle,
                    leadingIcon: Icons.restart_alt,
                    // No confirm dialog: this destroys nothing. It clears a
                    // single flag, and the flow it replays is four screens
                    // the user can walk straight back out of.
                    onTap: () => ref.read(onboardingServiceProvider).reset(),
                  ),
                ],
              ),
            ),
            AppSectionHeader(t.settingsStorageSection),
            Padding(
              padding: _pagePad,
              child: AppPanel(
                children: [
                  AppListRow(
                    title: t.settingsClearCookies,
                    subtitle: t.settingsClearCookiesSubtitle,
                    leadingIcon: Icons.cookie_outlined,
                    onTap: () => _confirmAndClear(
                      title: t.settingsClearCookies,
                      message: t.settingsClearCookiesSubtitle,
                      action: (m) => m.clearCookies(),
                    ),
                  ),
                  AppListRow(
                    title: t.settingsClearWebView,
                    subtitle: _browserBytes == null
                        ? t.settingsClearWebViewSubtitle
                        : '${t.settingsClearWebViewSubtitle} · '
                              '${t.settingsInUse(formatBytes(_browserBytes!, locale: Localizations.localeOf(context).toString()))}',
                    leadingIcon: Icons.public_off_outlined,
                    onTap: () => _confirmAndClear(
                      title: t.settingsClearWebView,
                      message: t.settingsClearWebViewSubtitle,
                      action: (m) => m.clearWebViewData(),
                    ),
                  ),
                  AppListRow(
                    title: t.settingsCleanupDatabase,
                    subtitle: t.settingsCleanupDatabaseSubtitle,
                    leadingIcon: Icons.cleaning_services_outlined,
                    onTap: _cleanupDatabase,
                  ),
                  AppListRow(
                    title: t.settingsClearCache,
                    subtitle: t.settingsClearCacheSubtitle,
                    leadingIcon: Icons.cleaning_services_outlined,
                    // No confirm: everything this drops re-fetches on its
                    // own, so the worst case is a moment of blank covers.
                    // Reserving the dialog for the two that actually sign
                    // you out keeps it meaningful.
                    onTap: () => _clear((m) => m.clearRegenerableCaches()),
                  ),
                ],
              ),
            ),

            const SizedBox(height: AppSpacing.xl),
            AppSectionHeader(t.settingsSecuritySection),
            Padding(
              padding: _pagePad,
              child: AppPanel(
                children: [
                  AppListRow(
                    title: t.settingsRevokePluginTrust,
                    subtitle: t.settingsRevokePluginTrustSubtitle,
                    leadingIcon: Icons.gpp_maybe_outlined,
                    destructive: true,
                    onTap: _revokePluginTrust,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Runs a clear and reports the outcome honestly — a failure says so
  /// rather than showing "Cleared" over something that didn't happen.
  /// A clear in flight: a second tap would start a second wipe of the
  /// same folders while the first still runs.
  bool _clearing = false;

  Future<void> _clear(
    Future<ClearOutcome> Function(CacheMaintenance) action,
  ) async {
    if (_clearing) return;
    _clearing = true;
    try {
      await _runClear(action);
    } finally {
      _clearing = false;
    }
  }

  Future<void> _runClear(
    Future<ClearOutcome> Function(CacheMaintenance) action,
  ) async {
    final t = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    // Read before the first await: `ref` is gone once the screen is.
    final imageCaches = [
      ref.read(contentImageCacheProvider),
      ref.read(pluginIconImageCacheProvider),
      // Where images were cached before they went through the guarded
      // caches; emptying it frees that space. Can go once no install
      // predates the change.
      DefaultCacheManager(),
    ];
    try {
      final jar = await ref.read(cookieJarProvider.future);
      final outcome = await action(
        CacheMaintenance(cookieJar: jar, imageCaches: imageCaches),
      );
      if (!mounted) return;
      unawaited(_measureBrowserData());
      if (outcome.ok && outcome.deferred) {
        messenger.showInfoToast(t.settingsClearedAtNextStart);
      } else if (outcome.ok) {
        messenger.showInfoToast(t.settingsCleared);
      } else {
        messenger.showErrorToast(t.settingsClearFailed);
      }
    } catch (_) {
      if (!mounted) return;
      messenger.showErrorToast(t.settingsClearFailed);
    }
  }

  /// Confirms first, for the clears that sign the user out of sources.
  /// Removes novels that were only ever browsed.
  ///
  /// Counts FIRST and puts the real numbers in the dialog. A destructive
  /// confirm that says "some items" is one the user cannot make an
  /// informed decision about — and if there is nothing to remove, the
  /// honest response is to say so rather than open a dialog about
  /// deleting nothing.
  Future<void> _cleanupDatabase() async {
    final t = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.maybeOf(context);
    final service = ref.read(databaseCleanupProvider);

    final preview = await service.preview();
    if (!mounted) return;
    if (preview.novels == 0) {
      messenger?.showInfoToast(t.settingsCleanupNothing);
      return;
    }

    final confirmed = await confirmPermanentAction(
      context: context,
      title: t.settingsCleanupDatabase,
      message: t.settingsCleanupConfirm(preview.novels, preview.chapters),
      confirmLabel: t.settingsCleanupDatabase,
      icon: Icons.cleaning_services_outlined,
    );
    if (!confirmed || !mounted) return;

    final removed = await service.run();
    if (!mounted) return;
    messenger?.showInfoToast(t.settingsCleanupDone(removed.novels));
  }

  Future<void> _confirmAndClear({
    required String title,
    required String message,
    required Future<ClearOutcome> Function(CacheMaintenance) action,
  }) async {
    final confirmed = await confirmPermanentAction(
      context: context,
      title: title,
      message: message,
      confirmLabel: title,
      icon: Icons.delete_sweep_outlined,
    );
    if (!confirmed || !mounted) return;
    await _clear(action);
  }

  /// Revokes every recorded source approval — at once, with Undo.
  ///
  /// Nothing is deleted: the records are kept, so Undo restores them
  /// exactly (a source reinstalled in the meantime keeps its new approval).
  /// What Undo cannot take back: a library update or download that ran in
  /// those seconds failed as "untrusted" and is logged as such — it runs
  /// again on its next turn.
  Future<void> _revokePluginTrust() async {
    if (_revoking) return;
    final t = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final trust = PluginTrustService(ref.read(databaseProvider));
    _revoking = true;
    final Map<String, String> before;
    try {
      before = await trust.snapshot();
      await trust.revokeAll();
    } catch (e) {
      log.w('[trust] revoke failed: $e');
      messenger.showErrorToast(t.settingsRevokePluginTrustFailed);
      return;
    } finally {
      _revoking = false;
    }
    messenger.showUndoToast(
      t.settingsRevokePluginTrustDone,
      undoLabel: t.commonUndo,
      onUndo: () => unawaited(
        trust.restoreRevoked(before).catchError((Object e) {
          log.w('[trust] undo revoke failed: $e');
          messenger.showErrorToast(t.settingsRevokePluginTrustUndoFailed);
        }),
      ),
    );
  }
}
