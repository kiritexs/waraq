// Settings → Advanced — user-configurable default User-Agent.
//
// The UA is sent with every source/plugin request (see
// `UserAgentInterceptor`). Some sources — especially behind Cloudflare —
// only respond to a real browser's UA, so this is the Mihon-style escape
// hatch: paste your phone/desktop browser's User-Agent. Empty = the
// built-in default. A Cloudflare per-host solved UA still overrides this
// for that host (the cf_clearance cookie is bound to it).

import 'package:flutter_cache_manager/flutter_cache_manager.dart'
    show DefaultCacheManager;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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
import '../../../widgets/adaptive/adaptive.dart';
import '../../../widgets/app_panel.dart';
import '../../../widgets/app_snack_bar.dart';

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
    // Plain showSnackBar (not the error helper) — this is a confirmation.
    messenger?.showSnackBar(SnackBar(content: Text(t.settingsUserAgentSaved)));
  }

  Future<void> _reset() async {
    await ref.read(appSettingsServiceProvider).setUserAgent(null);
    if (!mounted) return;
    setState(() => _controller.text = defaultUserAgent);
    FocusScope.of(context).unfocus();
  }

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
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.sm,
          AppSpacing.lg,
          AppSpacing.xl,
        ),
        children: [
          AppSectionHeader(t.settingsUserAgentTitle),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
            child: Text(
              t.settingsUserAgentDescription,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          TextField(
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
          const SizedBox(height: AppSpacing.md),
          Row(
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

          const SizedBox(height: AppSpacing.xl),
          AppPanel(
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
          AppSectionHeader(t.settingsStorageSection),
          AppPanel(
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
                subtitle: t.settingsClearWebViewSubtitle,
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

          const SizedBox(height: AppSpacing.xl),
          AppSectionHeader(t.settingsSecuritySection),
          AppPanel(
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
        ],
      ),
    );
  }

  /// Runs a clear and reports the outcome honestly — a failure says so
  /// rather than showing "Cleared" over something that didn't happen.
  Future<void> _clear(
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
      if (outcome.ok) {
        messenger.showSnackBar(SnackBar(content: Text(t.settingsCleared)));
      } else {
        messenger.showErrorSnackBar(
          SnackBar(content: Text(t.settingsClearFailed)),
        );
      }
    } catch (_) {
      if (!mounted) return;
      messenger.showErrorSnackBar(
        SnackBar(content: Text(t.settingsClearFailed)),
      );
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
      messenger?.showSnackBar(
        SnackBar(content: Text(t.settingsCleanupNothing)),
      );
      return;
    }

    final confirmed = await showAdaptiveDestructiveDialog(
      context: context,
      title: t.settingsCleanupDatabase,
      message: t.settingsCleanupConfirm(preview.novels, preview.chapters),
      destructiveLabel: t.settingsCleanupDatabase,
    );
    if (confirmed != true || !mounted) return;

    final removed = await service.run();
    if (!mounted) return;
    messenger?.showSnackBar(
      SnackBar(content: Text(t.settingsCleanupDone(removed.novels))),
    );
  }

  Future<void> _confirmAndClear({
    required String title,
    required String message,
    required Future<ClearOutcome> Function(CacheMaintenance) action,
  }) async {
    final confirmed = await showAdaptiveDestructiveDialog(
      context: context,
      title: title,
      message: message,
      destructiveLabel: title,
    );
    if (confirmed != true || !mounted) return;
    await _clear(action);
  }

  /// Clears every recorded source approval.
  ///
  /// Destructive in the "you will have work to do" sense rather than the
  /// data-loss sense — nothing is deleted, but every installed source
  /// stops running until it is reinstalled. That is a big enough
  /// consequence to confirm first.
  Future<void> _revokePluginTrust() async {
    final t = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await showAdaptiveDestructiveDialog(
      context: context,
      title: t.settingsRevokePluginTrust,
      message: t.settingsRevokePluginTrustSubtitle,
      destructiveLabel: t.settingsRevokePluginTrust,
    );
    if (confirmed != true || !mounted) return;
    await PluginTrustService(ref.read(databaseProvider)).revokeAll();
    messenger.showSnackBar(
      SnackBar(content: Text(t.settingsRevokePluginTrustDone)),
    );
  }
}
