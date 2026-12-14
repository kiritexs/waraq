// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Settings → Security.
//
// Two independent protections, presented separately because they defend
// against different things: app lock stops someone who has your unlocked
// phone, secure screen stops screenshots, screen recording, and the
// app-switcher thumbnail.
//
// The app-lock rows are DISABLED (with an explanation) on a device that
// cannot authenticate. Letting someone switch on a lock they can never
// satisfy would lock them out of their own library, and the only escape
// would be reinstalling the app.

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/security/app_lock_gate.dart';
import '../../../core/security/app_lock_service.dart';
import '../../../core/settings/app_settings_service.dart';
import '../../../core/theme/spacing.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../widgets/adaptive/adaptive.dart';
import '../../../widgets/app_panel.dart';
import '../../../widgets/content_width.dart';

/// Whether this device can authenticate at all. Resolved once — the
/// answer only changes if the user enrols a credential in system
/// settings, which they cannot do without leaving this screen.
final canAuthenticateProvider = FutureProvider<bool>((ref) {
  return ref.read(appLockServiceProvider).canAuthenticate();
});

class SettingsSecurityScreen extends ConsumerWidget {
  const SettingsSecurityScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final svc = ref.read(appSettingsServiceProvider);
    final mode =
        ref.watch(appLockModeProvider).valueOrNull ?? AppLockMode.never;
    final secure = ref.watch(secureScreenProvider).valueOrNull ?? false;
    // Assume unavailable until proven otherwise — offering a lock and
    // then failing to honour it is the worse error.
    final canAuth = ref.watch(canAuthenticateProvider).valueOrNull ?? false;

    return Scaffold(
      appBar: AppBar(title: Text(t.settingsSecurity)),
      body: ContentGutter(
        maxWidth: ContentWidths.settings,
        builder: (context, gutter) => ListView(
          padding: (const EdgeInsets.only(
            bottom: AppSpacing.xl,
          )).add(EdgeInsets.symmetric(horizontal: gutter)),
          children: [
            AppSectionHeader(t.settingsAppLock),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    canAuth
                        ? t.settingsAppLockSubtitle
                        : t.settingsAppLockUnavailable,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: canAuth ? scheme.onSurfaceVariant : scheme.error,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  AppPanel(
                    children: [
                      for (final option in AppLockMode.values)
                        AppListRow(
                          title: _modeLabel(t, option),
                          // "Never" stays tappable even without a
                          // credential, so someone who removes their
                          // device lock while ours is on can still turn
                          // it off.
                          onTap: (canAuth || option == AppLockMode.never)
                              ? () => svc.setAppLockMode(option)
                              : null,
                          trailing: option == mode
                              ? Icon(
                                  Icons.check,
                                  size: 18,
                                  color: scheme.primary,
                                )
                              : const SizedBox(width: 18),
                        ),
                    ],
                  ),
                ],
              ),
            ),

            if (AppLockService.secureScreenSupported) ...[
              AppSectionHeader(t.settingsSecureScreen),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                child: AppPanel(
                  children: [
                    AppListRow(
                      title: t.settingsSecureScreen,
                      subtitle: t.settingsSecureScreenSubtitle,
                      leadingIcon: Icons.screenshot_monitor_outlined,
                      trailing: AdaptiveSwitch(
                        value: secure,
                        onChanged: (next) => _setSecure(ref, next),
                      ),
                      onTap: () => _setSecure(ref, !secure),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// Persists the flag AND applies it immediately — a screenshot-blocking
  /// setting that only takes effect after a restart is a setting the user
  /// will reasonably believe is broken.
  Future<void> _setSecure(WidgetRef ref, bool enabled) async {
    await ref.read(appSettingsServiceProvider).setSecureScreen(enabled);
    await ref.read(appLockServiceProvider).setSecureScreen(enabled);
  }

  static String _modeLabel(AppLocalizations t, AppLockMode m) => switch (m) {
    AppLockMode.never => t.settingsAppLockNever,
    AppLockMode.immediately => t.settingsAppLockImmediately,
    AppLockMode.afterOneMinute => t.settingsAppLockOneMinute,
    AppLockMode.afterFiveMinutes => t.settingsAppLockFiveMinutes,
  };
}
