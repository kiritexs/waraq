// Settings → Appearance — Phase 5c.
//
// Theme-mode picker (Light / Dark / AMOLED Black / System) + locale
// picker (System / English / Arabic). Both persist via
// `AppSettingsService` and re-emit through their respective
// StreamProviders so `MaterialApp` rebuilds the theme / locale live.
//
// Future additions in this screen (later 5.x slices):
//   - "Use system colors (Material You)" toggle — Android only
//   - Reader theme preset picker — ARCHITECTURE.md §17.1
//   - Font picker for reader

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/settings/app_settings_service.dart';
import '../../../core/theme/spacing.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../widgets/adaptive/adaptive.dart';

class SettingsAppearanceScreen extends ConsumerWidget {
  const SettingsAppearanceScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final themeAsync = ref.watch(appThemeModeProvider);
    final localeAsync = ref.watch(appLocaleProvider);
    return Scaffold(
      appBar: AppBar(title: Text(t.settingsAppearance)),
      body: themeAsync.when(
        loading: () => const Center(child: AdaptiveProgressIndicator()),
        error: (e, _) => Center(child: Text('$e')),
        data: (currentTheme) => ListView(
          children: [
            _SectionHeader(label: t.settingsAppearanceThemeSection),
            ..._buildThemeTiles(t, currentTheme, (next) {
              ref.read(appSettingsServiceProvider).setThemeMode(next);
            }),
            const Divider(height: 1),
            _SectionHeader(label: t.settingsAppearanceLanguageSection),
            ..._buildLocaleTiles(
              t,
              localeAsync.valueOrNull,
              (next) => ref.read(appSettingsServiceProvider).setLocale(next),
            ),
          ],
        ),
      ),
    );
  }
}

List<Widget> _buildThemeTiles(
  AppLocalizations t,
  AppThemeMode current,
  ValueChanged<AppThemeMode> onChanged,
) {
  return [
    _ThemeModeTile(
      label: t.themeModeSystem,
      subtitle: t.themeModeSystemSubtitle,
      value: AppThemeMode.system,
      groupValue: current,
      onChanged: onChanged,
      icon: Icons.brightness_auto_outlined,
    ),
    _ThemeModeTile(
      label: t.themeModeLight,
      value: AppThemeMode.light,
      groupValue: current,
      onChanged: onChanged,
      icon: Icons.light_mode_outlined,
    ),
    _ThemeModeTile(
      label: t.themeModeDark,
      value: AppThemeMode.dark,
      groupValue: current,
      onChanged: onChanged,
      icon: Icons.dark_mode_outlined,
    ),
    _ThemeModeTile(
      label: t.themeModeAmoled,
      subtitle: t.themeModeAmoledSubtitle,
      value: AppThemeMode.amoled,
      groupValue: current,
      onChanged: onChanged,
      icon: Icons.contrast_outlined,
    ),
  ];
}

/// `null` selection maps to the "System" radio so the user can see
/// the locale they're inheriting from the device.
List<Widget> _buildLocaleTiles(
  AppLocalizations t,
  Locale? current,
  ValueChanged<Locale?> onChanged,
) {
  return [
    _LocaleTile(
      label: t.localeSystem,
      subtitle: t.localeSystemSubtitle,
      value: null,
      groupValue: current,
      onChanged: onChanged,
      icon: Icons.translate_outlined,
    ),
    _LocaleTile(
      label: 'English',
      value: const Locale('en'),
      groupValue: current,
      onChanged: onChanged,
      icon: Icons.language_outlined,
    ),
    _LocaleTile(
      label: 'العربية',
      value: const Locale('ar'),
      groupValue: current,
      onChanged: onChanged,
      icon: Icons.language_outlined,
    ),
  ];
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.sm,
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.titleSmall?.copyWith(
          color: scheme.primary,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _ThemeModeTile extends StatelessWidget {
  const _ThemeModeTile({
    required this.label,
    required this.value,
    required this.groupValue,
    required this.onChanged,
    required this.icon,
    this.subtitle,
  });

  final String label;
  final String? subtitle;
  final AppThemeMode value;
  final AppThemeMode groupValue;
  final ValueChanged<AppThemeMode> onChanged;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return RadioListTile<AppThemeMode>(
      value: value,
      groupValue: groupValue,
      onChanged: (v) {
        if (v != null) onChanged(v);
      },
      secondary: Icon(icon, color: scheme.primary),
      title: Text(label),
      subtitle: subtitle == null ? null : Text(subtitle!),
    );
  }
}

/// Locale tile — `value: null` represents "Follow system" so the
/// `RadioListTile<Locale?>` matches the StreamProvider's null
/// emission without a sentinel value.
class _LocaleTile extends StatelessWidget {
  const _LocaleTile({
    required this.label,
    required this.value,
    required this.groupValue,
    required this.onChanged,
    required this.icon,
    this.subtitle,
  });

  final String label;
  final String? subtitle;
  final Locale? value;
  final Locale? groupValue;
  final ValueChanged<Locale?> onChanged;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return RadioListTile<Locale?>(
      value: value,
      groupValue: groupValue,
      // Locale-radios accept nullable values — `value: null` IS the
      // System row.  Always invoke onChanged(value) since the user's
      // explicit tap should win even if it's a null re-select.
      onChanged: (v) => onChanged(v),
      secondary: Icon(icon, color: scheme.primary),
      title: Text(label),
      subtitle: subtitle == null ? null : Text(subtitle!),
    );
  }
}
