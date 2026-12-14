// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// The theme picker — Mihon's model, shared by Settings → Appearance and
// onboarding: System / Light / Dark as a segmented control, the colour
// themes as a row of mini app previews drawn in their own colours, and
// pure black as a switch for any theme (hidden on Light, where it does
// nothing).

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/settings/app_settings_service.dart';
import '../core/theme/app_color_theme.dart';
import '../core/theme/app_palette.dart';
import '../core/theme/spacing.dart';
import '../l10n/generated/app_localizations.dart';
import 'adaptive/adaptive.dart';
import 'app_panel.dart';
import 'app_segmented_control.dart';

class ThemePicker extends ConsumerWidget {
  const ThemePicker({super.key, this.inset = AppSpacing.lg});

  /// Side inset; a page that already pads its content passes 0, so the
  /// picker lines up with the page's own text.
  final double inset;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final settings = ref.read(appSettingsServiceProvider);
    final mode =
        ref.watch(appThemeModeProvider).valueOrNull ?? AppThemeMode.system;
    final choice =
        ref.watch(appThemeChoiceProvider).valueOrNull ??
        AppThemeChoice.fallback;
    const modes = [AppThemeMode.system, AppThemeMode.light, AppThemeMode.dark];
    // The previews show each theme as it would look right now.
    final dark = Theme.of(context).brightness == Brightness.dark;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: EdgeInsets.symmetric(horizontal: inset),
          child: TweenAnimationBuilder<double>(
            tween: Tween(end: modes.indexOf(mode).toDouble()),
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            builder: (context, position, _) => AppSegmentedControl(
              labels: [
                t.themeModeSystemShort,
                t.themeModeLight,
                t.themeModeDark,
              ],
              position: position,
              onSelected: (i) => settings.setThemeMode(modes[i]),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        _ThemeCards(
          inset: inset,
          selected: choice.theme,
          schemeOf: (theme) => dark
              ? AppPalette.dark(theme, choice.pureBlack)
              : AppPalette.light(theme),
          onSelected: settings.setColorTheme,
        ),
        if (mode != AppThemeMode.light)
          Padding(
            padding: EdgeInsets.fromLTRB(inset, AppSpacing.md, inset, 0),
            child: AppPanel(
              children: [
                AppListRow(
                  title: t.themePureBlack,
                  subtitle: t.themePureBlackSubtitle,
                  trailing: AdaptiveSwitch(
                    value: choice.pureBlack,
                    onChanged: settings.setPureBlack,
                  ),
                  onTap: () => settings.setPureBlack(!choice.pureBlack),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// The colour themes as a sideways-scrolling row of previews.
class _ThemeCards extends StatelessWidget {
  const _ThemeCards({
    required this.inset,
    required this.selected,
    required this.schemeOf,
    required this.onSelected,
  });

  final double inset;
  final AppColorTheme selected;
  final ColorScheme Function(AppColorTheme theme) schemeOf;
  final ValueChanged<AppColorTheme> onSelected;

  static const double _cardWidth = 80;
  static const double _cardHeight = 142;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final labelStyle = Theme.of(context).textTheme.labelMedium!;
    // A horizontal list needs a fixed height: the card plus two lines of
    // its name, at the user's text size.
    final nameHeight =
        MediaQuery.textScalerOf(context).scale(labelStyle.fontSize!) *
        (labelStyle.height ?? 1.3) *
        2;
    return SizedBox(
      height: _cardHeight + AppSpacing.sm + nameHeight + 2,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.symmetric(horizontal: inset),
        itemCount: AppColorTheme.values.length,
        separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.md),
        itemBuilder: (context, i) {
          final theme = AppColorTheme.values[i];
          return ThemePreviewCard(
            scheme: schemeOf(theme),
            name: theme.label(t),
            selected: theme == selected,
            onTap: () => onSelected(theme),
            width: _cardWidth,
            height: _cardHeight,
          );
        },
      ),
    );
  }
}

/// A mini app — title bar, two covers, an accent button, the floating
/// nav — drawn in [scheme], with [name] under it.
class ThemePreviewCard extends StatelessWidget {
  const ThemePreviewCard({
    super.key,
    required this.scheme,
    required this.name,
    required this.selected,
    required this.onTap,
    this.width = 80,
    this.height = 142,
  });

  final ColorScheme scheme;
  final String name;
  final bool selected;
  final VoidCallback onTap;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    // The frame and the name follow the app's own colours; only the
    // preview inside is drawn in [scheme].
    final app = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    Widget block(double w, double h, Color c, double r) => Container(
      width: w,
      height: h,
      decoration: BoxDecoration(
        color: c,
        borderRadius: BorderRadius.circular(r),
      ),
    );

    return Semantics(
      button: true,
      selected: selected,
      label: name,
      excludeSemantics: true,
      onTap: onTap,
      // The name selects too, not only the preview.
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: SizedBox(
          width: width,
          child: Column(
            children: [
              Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: onTap,
                  borderRadius: BorderRadius.circular(14),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    width: width,
                    height: height,
                    padding: const EdgeInsets.all(4),
                    // Drawn over the padding, so selecting a card does not
                    // shift the preview inside it.
                    foregroundDecoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: selected ? app.primary : app.outlineVariant,
                        width: selected ? 2.5 : 1,
                      ),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: ColoredBox(
                        color: scheme.surface,
                        child: Stack(
                          children: [
                            Padding(
                              padding: const EdgeInsetsDirectional.fromSTEB(
                                8,
                                9,
                                8,
                                0,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  block(34, 8, scheme.onSurface, 3),
                                  const SizedBox(height: 10),
                                  Row(
                                    children: [
                                      block(
                                        25,
                                        38,
                                        scheme.surfaceContainerHigh,
                                        5,
                                      ),
                                      const SizedBox(width: 5),
                                      block(
                                        25,
                                        38,
                                        scheme.surfaceContainerHigh,
                                        5,
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  block(44, 12, scheme.primary, 6),
                                ],
                              ),
                            ),
                            if (selected)
                              PositionedDirectional(
                                top: 5,
                                end: 5,
                                child: Container(
                                  width: 15,
                                  height: 15,
                                  decoration: BoxDecoration(
                                    color: scheme.primary,
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(
                                    Icons.check,
                                    size: 10,
                                    color: scheme.onPrimary,
                                  ),
                                ),
                              ),
                            Positioned(
                              left: 6,
                              right: 6,
                              bottom: 6,
                              height: 16,
                              child: Container(
                                decoration: BoxDecoration(
                                  color: scheme.surfaceContainerLow,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                alignment: Alignment.center,
                                child: block(18, 7, scheme.primary, 4),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                name,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: text.labelMedium?.copyWith(
                  color: app.onSurface,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

extension AppColorThemeLabel on AppColorTheme {
  String label(AppLocalizations t) => switch (this) {
    AppColorTheme.indigo => t.colorThemeIndigo,
    AppColorTheme.midnight => t.colorThemeMidnight,
    AppColorTheme.teal => t.colorThemeTeal,
    AppColorTheme.rose => t.colorThemeRose,
    AppColorTheme.amber => t.colorThemeAmber,
    AppColorTheme.mono => t.colorThemeMono,
  };
}
