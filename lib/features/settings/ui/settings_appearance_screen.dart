// Settings → Appearance — Phase 5c.
//
// Theme-mode picker (Light / Dark / AMOLED Black / System). Persists
// the choice via `AppSettingsService.setThemeMode` so it survives app
// restarts; `MaterialApp` watches the same provider and rebuilds the
// theme live as the user taps.
//
// Future additions in this screen (later 5.x slices):
//   - "Use system colors (Material You)" toggle — Android only
//   - Locale picker (en / ar)
//   - Reader theme preset picker — ARCHITECTURE.md §17.1
//   - Font picker for reader

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/settings/app_settings_service.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../widgets/adaptive/adaptive.dart';

class SettingsAppearanceScreen extends ConsumerWidget {
  const SettingsAppearanceScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final currentAsync = ref.watch(appThemeModeProvider);
    return Scaffold(
      appBar: AppBar(title: Text(t.settingsAppearance)),
      body: currentAsync.when(
        loading: () => const Center(child: AdaptiveProgressIndicator()),
        error: (e, _) => Center(child: Text('$e')),
        data: (current) => _ThemeModeList(
          current: current,
          onChanged: (next) {
            // Fire-and-forget — the StreamProvider re-emits on write
            // so the list rebuilds with the new selection.
            ref.read(appSettingsServiceProvider).setThemeMode(next);
          },
        ),
      ),
    );
  }
}

class _ThemeModeList extends StatelessWidget {
  const _ThemeModeList({required this.current, required this.onChanged});

  final AppThemeMode current;
  final ValueChanged<AppThemeMode> onChanged;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return ListView(
      children: [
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
      ],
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
