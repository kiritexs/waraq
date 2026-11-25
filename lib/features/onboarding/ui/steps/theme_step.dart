// Theme.
//
// Each row carries a live swatch of the scheme it selects, built from
// the real palette rather than hand-picked hexes — a named list of
// modes tells someone who has never used the app nothing, and a swatch
// that drifts from the actual theme is worse than none.

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/settings/app_settings_service.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/spacing.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../../widgets/app_icon.dart';
import 'choice_tile.dart';
import 'onboarding_step.dart';

class ThemeStep extends OnboardingStep {
  const ThemeStep();

  @override
  String title(AppLocalizations t) => t.onboardingThemeTitle;

  @override
  String body(AppLocalizations t) => t.onboardingThemeBody;

  @override
  Widget build(BuildContext context) => const _ThemeBody();
}

class _ThemeBody extends ConsumerWidget {
  const _ThemeBody();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final current = ref.watch(appThemeModeProvider).valueOrNull;
    final settings = ref.read(appSettingsServiceProvider);

    Widget tile(
      AppThemeMode mode,
      String label,
      String? sublabel,
      IconData icon,
      ColorScheme swatch,
    ) => ChoiceTile(
      label: label,
      sublabel: sublabel,
      icon: icon,
      selected: current == mode,
      onTap: () => settings.setThemeMode(mode),
      trailing: _Swatch(scheme: swatch, selected: current == mode),
    );

    final light = buildLightTheme().colorScheme;
    final dark = buildDarkTheme().colorScheme;
    final amoled = buildAmoledTheme().colorScheme;
    final system = MediaQuery.platformBrightnessOf(context) == Brightness.dark
        ? dark
        : light;

    return ListView(
      padding: const EdgeInsets.only(bottom: AppSpacing.xl),
      children: [
        tile(
          AppThemeMode.system,
          t.themeModeSystem,
          t.themeModeSystemSubtitle,
          AppIcons.themeSystem,
          system,
        ),
        tile(
          AppThemeMode.light,
          t.themeModeLight,
          null,
          AppIcons.themeLight,
          light,
        ),
        tile(
          AppThemeMode.dark,
          t.themeModeDark,
          null,
          AppIcons.themeDark,
          dark,
        ),
        tile(
          AppThemeMode.amoled,
          t.themeModeAmoled,
          t.themeModeAmoledSubtitle,
          AppIcons.themeAmoled,
          amoled,
        ),
      ],
    );
  }
}

/// Three stacked chips showing a scheme's page, panel and accent.
///
/// Read off the real ColorScheme, so it cannot fall out of step with
/// the theme it advertises.
class _Swatch extends StatelessWidget {
  const _Swatch({required this.scheme, required this.selected});

  final ColorScheme scheme;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final outline = Theme.of(context).colorScheme.outlineVariant;
    Widget chip(Color c) => Container(
      width: 14,
      height: 22,
      decoration: BoxDecoration(
        color: c,
        border: Border.all(color: outline, width: 0.6),
        borderRadius: BorderRadius.circular(4),
      ),
    );

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        chip(scheme.surface),
        const SizedBox(width: 3),
        chip(scheme.surfaceContainerHigh),
        const SizedBox(width: 3),
        chip(scheme.primary),
        if (selected) ...[
          const SizedBox(width: AppSpacing.md),
          Icon(Icons.check_circle, size: 20, color: scheme.primary),
        ],
      ],
    );
  }
}
