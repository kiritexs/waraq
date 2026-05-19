// Settings → Appearance — Phase 5c.
//
// Repainted 2026-05-18 with custom panels: the M3 RadioListTile look
// felt heavy / dated. Now the theme + language pickers are grouped
// AppPanels with each option as an AppListRow showing a checkmark on
// the right when selected — same UX, looks like Linear / Notion.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/settings/app_settings_service.dart';
import '../../../core/theme/spacing.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../widgets/adaptive/adaptive.dart';
import '../../../widgets/app_icon.dart';
import '../../../widgets/app_panel.dart';

class SettingsAppearanceScreen extends ConsumerWidget {
  const SettingsAppearanceScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final themeAsync = ref.watch(appThemeModeProvider);
    final localeAsync = ref.watch(appLocaleProvider);
    final readerPresetAsync = ref.watch(readerThemePresetProvider);
    return Scaffold(
      appBar: AppBar(title: Text(t.settingsAppearance)),
      body: themeAsync.when(
        loading: () => const Center(child: AdaptiveProgressIndicator()),
        error: (e, _) => Center(child: Text('$e')),
        data: (currentTheme) => ListView(
          padding: const EdgeInsets.only(bottom: AppSpacing.xl),
          children: [
            AppSectionHeader(t.settingsAppearanceThemeSection),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              child: AppPanel(
                children: _buildThemeRows(t, currentTheme, (next) {
                  ref.read(appSettingsServiceProvider).setThemeMode(next);
                }),
              ),
            ),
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
            AppSectionHeader(t.settingsAppearanceReaderSection),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              child: AppPanel(
                children: _buildReaderPresetRows(
                  t,
                  readerPresetAsync.valueOrNull ?? ReaderThemePreset.followApp,
                  (next) => ref
                      .read(appSettingsServiceProvider)
                      .setReaderThemePreset(next),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

List<Widget> _buildThemeRows(
  AppLocalizations t,
  AppThemeMode current,
  ValueChanged<AppThemeMode> onChanged,
) {
  Widget tile(
    String label,
    String? subtitle,
    AppThemeMode value,
    IconData icon,
  ) => _PickerRow(
    label: label,
    subtitle: subtitle,
    icon: icon,
    selected: current == value,
    onTap: () => onChanged(value),
  );
  return [
    tile(
      t.themeModeSystem,
      t.themeModeSystemSubtitle,
      AppThemeMode.system,
      AppIcons.themeSystem,
    ),
    tile(t.themeModeLight, null, AppThemeMode.light, AppIcons.themeLight),
    tile(t.themeModeDark, null, AppThemeMode.dark, AppIcons.themeDark),
    tile(
      t.themeModeAmoled,
      t.themeModeAmoledSubtitle,
      AppThemeMode.amoled,
      AppIcons.themeAmoled,
    ),
  ];
}

/// Reader theme rows — same picker pattern. The `followApp` choice
/// inherits whatever the app theme is doing (most users won't want
/// to set a separate reader theme).
List<Widget> _buildReaderPresetRows(
  AppLocalizations t,
  ReaderThemePreset current,
  ValueChanged<ReaderThemePreset> onChanged,
) {
  Widget tile(
    String label,
    String? subtitle,
    ReaderThemePreset value,
    IconData icon,
  ) => _PickerRow(
    label: label,
    subtitle: subtitle,
    icon: icon,
    selected: current == value,
    onTap: () => onChanged(value),
  );
  return [
    tile(
      t.readerThemeFollowApp,
      t.readerThemeFollowAppSubtitle,
      ReaderThemePreset.followApp,
      AppIcons.themeSystem,
    ),
    tile(
      t.readerThemeLight,
      null,
      ReaderThemePreset.light,
      AppIcons.themeLight,
    ),
    tile(t.readerThemeSepia, null, ReaderThemePreset.sepia, AppIcons.book),
    tile(t.readerThemeDark, null, ReaderThemePreset.dark, AppIcons.themeDark),
    tile(
      t.readerThemeAmoled,
      null,
      ReaderThemePreset.amoled,
      AppIcons.themeAmoled,
    ),
  ];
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
    required this.icon,
    required this.selected,
    required this.onTap,
    this.subtitle,
  });

  final String label;
  final String? subtitle;
  final IconData icon;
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
