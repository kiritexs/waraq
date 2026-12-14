// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// More tab — quick modes, then everything that isn't a main tab.
//
// Refactored 2026-05-18 to use the custom AppPanel + AppListRow
// widgets instead of Material ListTiles — the M3 chrome was the
// thing that read as "default Flutter app".
//
// Restructured 2026-08-25. It had grown into one flat list of five
// unrelated rows with inconsistent affordances (some with chevrons,
// some without). Two changes:
//
//   1. GROUPED BY WHAT THE ROW IS ABOUT — your reading, versus the app
//      itself. Five items is exactly where a flat list stops being
//      scannable and starts being a pile.
//   2. THE TWO GLOBAL MODES ARE TOGGLES HERE, not buried in Settings.
//      Downloaded-only and incognito are flipped situationally — about
//      to get on a plane, handing someone your phone — so they belong
//      one tap from the nav bar, not three levels deep. Mihon puts the
//      same two in the same place, for the same reason. They remain in
//      Settings too; this is a shortcut, not a move.

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/settings/app_settings_service.dart';
import '../../../core/theme/spacing.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../widgets/adaptive/adaptive.dart';
import '../../../widgets/app_icon.dart';
import '../../../widgets/app_panel.dart';
import '../../../widgets/content_width.dart';

class MoreScreen extends ConsumerWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final nav = ref.watch(navPreferencesProvider);
    final svc = ref.read(appSettingsServiceProvider);
    final downloadedOnly =
        ref.watch(downloadedOnlyModeProvider).valueOrNull ?? false;
    final incognito = ref.watch(incognitoModeProvider).valueOrNull ?? false;

    return Scaffold(
      appBar: AppBar(title: Text(t.tabMore)),
      body: ContentGutter(
        builder: (context, gutter) => ListView(
          padding: EdgeInsets.only(
            left: gutter,
            right: gutter,
            bottom: AppSpacing.xl + MediaQuery.paddingOf(context).bottom,
          ),
          children: [
            // ── Quick modes ──
            _Section(
              children: [
                AppListRow(
                  title: t.settingsDownloadedOnlyMode,
                  subtitle: t.settingsDownloadedOnlySubtitle,
                  leadingIcon: Icons.cloud_off_outlined,
                  trailing: AdaptiveSwitch(
                    value: downloadedOnly,
                    onChanged: svc.setDownloadedOnlyMode,
                  ),
                  onTap: () => svc.setDownloadedOnlyMode(!downloadedOnly),
                ),
                AppListRow(
                  title: t.settingsIncognitoMode,
                  subtitle: t.settingsIncognitoModeSubtitle,
                  leadingIcon: Icons.visibility_off_outlined,
                  trailing: AdaptiveSwitch(
                    value: incognito,
                    onChanged: svc.setIncognitoMode,
                  ),
                  onTap: () => svc.setIncognitoMode(!incognito),
                ),
              ],
            ),

            // ── Your reading ──
            AppSectionHeader(t.moreSectionLibrary),
            _Section(
              children: [
                // Turning a tab off in Settings hides the BUTTON, never the
                // screen — so whichever is hidden surfaces here instead.
                // Without this, "Show History: off" would quietly delete a
                // feature, which is not what a visibility switch promises.
                // They lead the section because they are primary
                // destinations demoted into a menu, not extras.
                if (!nav.showUpdates)
                  _NavRow(
                    title: t.tabUpdates,
                    icon: AppIcons.updatesOutlined,
                    route: '/updates',
                  ),
                if (!nav.showHistory)
                  _NavRow(
                    title: t.tabHistory,
                    icon: AppIcons.historyOutlined,
                    route: '/history',
                  ),
                _NavRow(
                  title: t.moreUpcoming,
                  subtitle: t.moreUpcomingSubtitle,
                  icon: Icons.event_outlined,
                  route: '/more/upcoming',
                ),
                _NavRow(
                  title: t.moreStats,
                  subtitle: t.moreStatsSubtitle,
                  icon: Icons.insights_outlined,
                  route: '/more/stats',
                ),
                _NavRow(
                  title: t.moreDownloads,
                  subtitle: t.moreDownloadsSubtitle,
                  icon: Icons.download_outlined,
                  route: '/more/downloads',
                ),
              ],
            ),

            // ── The app ──
            AppSectionHeader(t.moreSectionApp),
            _Section(
              children: [
                _NavRow(
                  title: t.moreSettings,
                  subtitle: t.moreSettingsSubtitle,
                  icon: AppIcons.settings,
                  route: '/more/settings',
                ),
                _NavRow(
                  title: t.moreAbout,
                  subtitle: t.moreAboutTagline,
                  icon: AppIcons.about,
                  route: '/more/about',
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// A panel with the page's standard horizontal inset.
class _Section extends StatelessWidget {
  const _Section({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.sm,
        AppSpacing.lg,
        0,
      ),
      child: AppPanel(children: children),
    );
  }
}

/// A row that navigates. Exists so every such row is identical —
/// previously some carried a chevron and some didn't, which quietly
/// implied a difference in behaviour that wasn't there.
class _NavRow extends StatelessWidget {
  const _NavRow({
    required this.title,
    required this.icon,
    required this.route,
    this.subtitle,
  });

  final String title;
  final String? subtitle;
  final IconData icon;
  final String route;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AppListRow(
      title: title,
      subtitle: subtitle,
      leadingIcon: icon,
      // Small and muted — far softer than M3's default chevron.
      trailing: Icon(
        Icons.chevron_right,
        size: 18,
        color: scheme.onSurfaceVariant,
      ),
      onTap: () => context.push(route),
    );
  }
}
