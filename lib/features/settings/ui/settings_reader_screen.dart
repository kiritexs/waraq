// Settings → Reader — Phase 5c slice 7.
//
// One-stop shop for everything that affects how chapters look on the
// reader screen: theme preset (Follow app / Light / Sepia / Dark /
// AMOLED), font size, line height. Lifted out of Settings →
// Appearance per user feedback ("reader settings should have separate
// sub-tab"). The same controls are also reachable mid-read via the
// gear icon on `ReaderScreen` (separate sheet UI — see
// `reader_settings_sheet.dart`); both surfaces persist via the same
// `AppSettingsService` keys.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/settings/app_settings_service.dart';
import '../../../core/theme/spacing.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../widgets/adaptive/adaptive.dart';
import '../../../widgets/app_panel.dart';
import '../../../widgets/error_state.dart';

class SettingsReaderScreen extends ConsumerWidget {
  const SettingsReaderScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final presetAsync = ref.watch(readerThemePresetProvider);
    final fontSizeAsync = ref.watch(readerFontSizeProvider);
    final lineHeightAsync = ref.watch(readerLineHeightProvider);
    return Scaffold(
      appBar: AppBar(title: Text(t.settingsReader)),
      body: presetAsync.when(
        loading: () => const Center(child: AdaptiveProgressIndicator()),
        error: (e, _) => ErrorState(
          message: t.settingsLoadFailed,
          details: e.toString(),
          retryLabel: t.commonRetry,
          onRetry: () => ref.invalidate(readerThemePresetProvider),
        ),
        data: (currentPreset) {
          final svc = ref.read(appSettingsServiceProvider);
          final fontSize = fontSizeAsync.valueOrNull ?? 18;
          final lineHeight = lineHeightAsync.valueOrNull ?? 1.7;
          return ListView(
            padding: const EdgeInsets.only(bottom: AppSpacing.xl),
            children: [
              AppSectionHeader(t.settingsAppearanceReaderSection),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                child: AppPanel(
                  children: _readerPresetRows(
                    t: t,
                    current: currentPreset,
                    onChanged: svc.setReaderThemePreset,
                  ),
                ),
              ),
              AppSectionHeader(t.readerSettingsTypographySection),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                child: AppPanel(
                  children: [
                    _ReaderSliderRow(
                      label: t.readerSettingsFontSize,
                      trailing: '${fontSize}sp',
                      value: fontSize.toDouble(),
                      min: 12,
                      max: 28,
                      divisions: 16,
                      onChanged: (v) => svc.setReaderFontSize(v.round()),
                    ),
                    _ReaderSliderRow(
                      label: t.readerSettingsLineHeight,
                      trailing: lineHeight.toStringAsFixed(2),
                      value: lineHeight,
                      min: 1.4,
                      max: 2.2,
                      divisions: 16,
                      onChanged: svc.setReaderLineHeight,
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Theme-preset rows with swatches — same UX as
/// `_buildReaderPresetRows` in `settings_appearance_screen.dart`,
/// kept as a separate copy because the two screens import different
/// widget sets and the helper is only ~30 lines.
List<Widget> _readerPresetRows({
  required AppLocalizations t,
  required ReaderThemePreset current,
  required ValueChanged<ReaderThemePreset> onChanged,
}) {
  Widget tile(String label, String? subtitle, ReaderThemePreset value) =>
      _ReaderPresetRow(
        label: label,
        subtitle: subtitle,
        preset: value,
        selected: current == value,
        onTap: () => onChanged(value),
      );
  return [
    tile(
      t.readerThemeFollowApp,
      t.readerThemeFollowAppSubtitle,
      ReaderThemePreset.followApp,
    ),
    tile(t.readerThemeLight, null, ReaderThemePreset.light),
    tile(t.readerThemeSepia, null, ReaderThemePreset.sepia),
    tile(t.readerThemeDark, null, ReaderThemePreset.dark),
    tile(t.readerThemeAmoled, null, ReaderThemePreset.amoled),
  ];
}

class _ReaderPresetRow extends StatelessWidget {
  const _ReaderPresetRow({
    required this.label,
    required this.preset,
    required this.selected,
    required this.onTap,
    this.subtitle,
  });

  final String label;
  final String? subtitle;
  final ReaderThemePreset preset;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AppListRow(
      title: label,
      subtitle: subtitle,
      leading: _ReaderPresetSwatch(preset: preset),
      onTap: onTap,
      trailing: selected
          ? Icon(Icons.check, size: 18, color: scheme.primary)
          : const SizedBox(width: 18),
    );
  }
}

/// 22dp swatch — bg disc + 6dp text-colour dot. `followApp` is a
/// split disc to signal "inherits from the app theme".
class _ReaderPresetSwatch extends StatelessWidget {
  const _ReaderPresetSwatch({required this.preset});

  final ReaderThemePreset preset;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    if (preset == ReaderThemePreset.followApp) {
      return Container(
        width: 22,
        height: 22,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: scheme.outlineVariant, width: 0.6),
        ),
        child: ClipOval(
          child: Row(
            children: [
              Expanded(child: Container(color: scheme.surface)),
              Expanded(child: Container(color: scheme.inverseSurface)),
            ],
          ),
        ),
      );
    }
    final colors = resolveReaderColors(preset);
    return Container(
      width: 22,
      height: 22,
      decoration: BoxDecoration(
        color: colors.background ?? scheme.surface,
        shape: BoxShape.circle,
        border: Border.all(color: scheme.outlineVariant, width: 0.6),
      ),
      child: Center(
        child: Container(
          width: 6,
          height: 6,
          decoration: BoxDecoration(
            color: colors.text ?? scheme.onSurface,
            shape: BoxShape.circle,
          ),
        ),
      ),
    );
  }
}

/// Slider laid out like the in-reader sheet — title + value chip on
/// top, slider below.  Lives inside an [AppPanel] so the row matches
/// the rest of the Settings density.
class _ReaderSliderRow extends StatelessWidget {
  const _ReaderSliderRow({
    required this.label,
    required this.trailing,
    required this.value,
    required this.min,
    required this.max,
    required this.divisions,
    required this.onChanged,
  });

  final String label;
  final String trailing;
  final double value;
  final double min;
  final double max;
  final int divisions;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 14, AppSpacing.lg, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: text.bodyLarge?.copyWith(fontWeight: FontWeight.w500),
                ),
              ),
              Text(
                trailing,
                style: text.labelMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 3,
              overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
            ),
            child: AdaptiveSlider(
              value: value.clamp(min, max),
              min: min,
              max: max,
              divisions: divisions,
              onChanged: onChanged,
            ),
          ),
        ],
      ),
    );
  }
}
