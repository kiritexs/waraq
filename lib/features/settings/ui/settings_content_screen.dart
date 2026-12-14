// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Settings → Content — Phase 5c. Repainted 2026-05-18.
//
// Two groups of toggles inside grouped AppPanels:
//   - General: incognito, downloaded-only — the two global modes that
//     change how the whole app behaves, so they belong above the
//     narrower source filter rather than buried under it.
//   - Content: show NSFW sources.
//
// Custom switch styling lives in app_theme.dart's switchTheme so the
// stock Switch widget already matches the new palette.

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/settings/app_settings_service.dart';
import '../../../core/theme/spacing.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../widgets/app_icon.dart';
import '../../../widgets/app_panel.dart';
import '../../../widgets/content_width.dart';
import '../../../widgets/adaptive/adaptive.dart';

class SettingsContentScreen extends ConsumerWidget {
  const SettingsContentScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final showNsfw = ref.watch(showNsfwSourcesProvider).valueOrNull ?? false;
    final incognito = ref.watch(incognitoModeProvider).valueOrNull ?? false;
    final downloadedOnly =
        ref.watch(downloadedOnlyModeProvider).valueOrNull ?? false;
    final hideInLibrary =
        ref.watch(hideInLibraryResultsProvider).valueOrNull ?? false;
    return Scaffold(
      appBar: AppBar(title: Text(t.settingsContent)),
      body: ContentGutter(
        maxWidth: ContentWidths.settings,
        builder: (context, gutter) => ListView(
          padding: (const EdgeInsets.only(
            bottom: AppSpacing.xl,
          )).add(EdgeInsets.symmetric(horizontal: gutter)),
          children: [
            AppSectionHeader(t.settingsGeneralSection),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              child: AppPanel(
                children: [
                  AppListRow(
                    title: t.settingsIncognitoMode,
                    subtitle: t.settingsIncognitoModeSubtitle,
                    leadingIcon: Icons.visibility_off_outlined,
                    trailing: AdaptiveSwitch(
                      value: incognito,
                      onChanged: (next) => ref
                          .read(appSettingsServiceProvider)
                          .setIncognitoMode(next),
                    ),
                    onTap: () => ref
                        .read(appSettingsServiceProvider)
                        .setIncognitoMode(!incognito),
                  ),
                  AppListRow(
                    title: t.settingsDownloadedOnlyMode,
                    subtitle: t.settingsDownloadedOnlySubtitle,
                    leadingIcon: Icons.cloud_off_outlined,
                    trailing: AdaptiveSwitch(
                      value: downloadedOnly,
                      onChanged: (next) => ref
                          .read(appSettingsServiceProvider)
                          .setDownloadedOnlyMode(next),
                    ),
                    onTap: () => ref
                        .read(appSettingsServiceProvider)
                        .setDownloadedOnlyMode(!downloadedOnly),
                  ),
                ],
              ),
            ),
            AppSectionHeader(t.settingsContent),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              child: AppPanel(
                children: [
                  AppListRow(
                    title: t.settingsHideInLibrary,
                    subtitle: t.settingsHideInLibrarySubtitle,
                    leadingIcon: Icons.filter_alt_outlined,
                    trailing: AdaptiveSwitch(
                      value: hideInLibrary,
                      onChanged: (next) => ref
                          .read(appSettingsServiceProvider)
                          .setHideInLibraryResults(next),
                    ),
                    onTap: () => ref
                        .read(appSettingsServiceProvider)
                        .setHideInLibraryResults(!hideInLibrary),
                  ),
                  AppListRow(
                    title: t.settingsShowNsfwSources,
                    subtitle: t.settingsShowNsfwSourcesSubtitle,
                    leadingIcon: AppIcons.noNsfw,
                    trailing: AdaptiveSwitch(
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
      ),
    );
  }
}
