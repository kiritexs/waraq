// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Settings → Appearance — Phase 5c.
//
// Repainted 2026-05-18 with custom panels: the M3 RadioListTile look
// felt heavy / dated. Now the theme + language pickers are grouped
// AppPanels with each option as an AppListRow showing a checkmark on
// the right when selected — same UX, looks like Linear / Notion.

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/settings/app_settings_service.dart';
import '../../../core/settings/nav_preferences.dart';
import '../../../core/theme/spacing.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../widgets/adaptive/adaptive.dart';
import '../../../widgets/app_icon.dart';
import '../../../widgets/app_panel.dart';
import '../../../widgets/error_state.dart';
import '../../../widgets/content_width.dart';
import '../../../widgets/theme_picker.dart';

class SettingsAppearanceScreen extends ConsumerWidget {
  const SettingsAppearanceScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final themeAsync = ref.watch(appThemeModeProvider);
    final localeAsync = ref.watch(appLocaleProvider);
    final nav = ref.watch(navPreferencesProvider);
    final settings = ref.read(appSettingsServiceProvider);
    return Scaffold(
      appBar: AppBar(title: Text(t.settingsAppearance)),
      body: themeAsync.when(
        loading: () => const Center(child: AdaptiveProgressIndicator()),
        error: (e, _) => ErrorState(
          message: t.settingsLoadFailed,
          details: e.toString(),
          retryLabel: t.commonRetry,
          onRetry: () => ref.invalidate(appThemeModeProvider),
        ),
        data: (currentTheme) => ContentGutter(
          maxWidth: ContentWidths.settings,
          builder: (context, gutter) => ListView(
            padding: (const EdgeInsets.only(
              bottom: AppSpacing.xl,
            )).add(EdgeInsets.symmetric(horizontal: gutter)),
            children: [
              AppSectionHeader(t.settingsAppearanceThemeSection),
              const ThemePicker(),
              AppSectionHeader(t.settingsAppearanceLanguageSection),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                child: AppPanel(
                  children: _buildLocaleRows(
                    t,
                    localeAsync.valueOrNull,
                    (next) =>
                        ref.read(appSettingsServiceProvider).setLocale(next),
                  ),
                ),
              ),

              AppSectionHeader(t.settingsNavStyle),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                child: AppPanel(
                  children: [
                    _PickerRow(
                      label: t.navStyleAnchored,
                      subtitle: t.navStyleAnchoredSubtitle,
                      icon: Icons.rectangle_outlined,
                      selected: nav.style == NavStyle.anchored,
                      onTap: () => settings.setNavStyle(NavStyle.anchored),
                    ),
                    _PickerRow(
                      label: t.navStyleFloating,
                      subtitle: t.navStyleFloatingSubtitle,
                      icon: Icons.crop_16_9_outlined,
                      selected: nav.style == NavStyle.floating,
                      onTap: () => settings.setNavStyle(NavStyle.floating),
                    ),
                  ],
                ),
              ),

              AppSectionHeader(t.settingsNavLabels),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                child: AppPanel(
                  children: [
                    for (final entry in <(NavLabels, String)>[
                      (NavLabels.all, t.navLabelsAll),
                      (NavLabels.selectedOnly, t.navLabelsSelected),
                      (NavLabels.besideSelected, t.navLabelsBeside),
                      (NavLabels.none, t.navLabelsNone),
                    ])
                      _PickerRow(
                        label: entry.$2,
                        selected: nav.labels == entry.$1,
                        onTap: () => settings.setNavLabels(entry.$1),
                      ),
                  ],
                ),
              ),

              AppSectionHeader(t.settingsNavTabs),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                child: AppPanel(
                  children: [
                    AppListRow(
                      title: t.settingsNavShowUpdates,
                      leadingIcon: AppIcons.updatesOutlined,
                      trailing: AdaptiveSwitch(
                        value: nav.showUpdates,
                        onChanged: settings.setShowUpdatesTab,
                      ),
                    ),
                    AppListRow(
                      title: t.settingsNavShowHistory,
                      leadingIcon: AppIcons.historyOutlined,
                      trailing: AdaptiveSwitch(
                        value: nav.showHistory,
                        onChanged: settings.setShowHistoryTab,
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(
                  AppSpacing.lg + AppSpacing.xs,
                  AppSpacing.sm,
                  AppSpacing.lg,
                  0,
                ),
                child: Text(
                  t.settingsNavTabsHint,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

List<Widget> _buildLocaleRows(
  AppLocalizations t,
  Locale? current,
  ValueChanged<Locale?> onChanged,
) {
  Widget tile(String label, String? subtitle, Locale? value, IconData icon) =>
      _PickerRow(
        label: label,
        subtitle: subtitle,
        icon: icon,
        selected: current == value,
        onTap: () => onChanged(value),
      );
  return [
    tile(t.localeSystem, t.localeSystemSubtitle, null, AppIcons.translate),
    tile('English', null, const Locale('en'), AppIcons.language),
    tile('العربية', null, const Locale('ar'), AppIcons.language),
  ];
}

/// A picker-style AppListRow — when [selected], shows a single
/// accent checkmark on the right. No radio circles, no big tinted
/// indicator pills.
class _PickerRow extends StatelessWidget {
  const _PickerRow({
    required this.label,
    required this.selected,
    required this.onTap,
    this.subtitle,
    this.icon,
  });

  final String label;
  final String? subtitle;
  final IconData? icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AppListRow(
      title: label,
      subtitle: subtitle,
      leadingIcon: icon,
      onTap: onTap,
      trailing: selected
          ? Icon(Icons.check, size: 18, color: scheme.primary)
          : const SizedBox(width: 18),
    );
  }
}

/// A lighter header for a group INSIDE a section.
///
/// `AppSectionHeader` upper-cases and spaces its label, which is right
/// for a top-level section but too loud three times in a row under one.
