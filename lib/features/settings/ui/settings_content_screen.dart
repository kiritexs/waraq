// Settings → Content — Phase 5c. Repainted 2026-05-18.
//
// Single toggle (Show NSFW sources) hosted inside a grouped AppPanel.
// Custom switch styling lives in app_theme.dart's switchTheme so the
// stock Switch widget already matches the new palette.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/settings/app_settings_service.dart';
import '../../../core/theme/spacing.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../widgets/app_icon.dart';
import '../../../widgets/app_panel.dart';

class SettingsContentScreen extends ConsumerWidget {
  const SettingsContentScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final showNsfw = ref.watch(showNsfwSourcesProvider).valueOrNull ?? false;
    return Scaffold(
      appBar: AppBar(title: Text(t.settingsContent)),
      body: ListView(
        padding: const EdgeInsets.only(bottom: AppSpacing.xl),
        children: [
          AppSectionHeader(t.settingsContent),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
            child: AppPanel(
              children: [
                AppListRow(
                  title: t.settingsShowNsfwSources,
                  subtitle: t.settingsShowNsfwSourcesSubtitle,
                  leadingIcon: AppIcons.noNsfw,
                  trailing: Switch(
                    value: showNsfw,
                    onChanged: (next) => ref
                        .read(appSettingsServiceProvider)
                        .setShowNsfwSources(next),
                  ),
                  onTap: () => ref
                      .read(appSettingsServiceProvider)
                      .setShowNsfwSources(!showNsfw),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
