// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

/// The app's colour themes — Mihon's model: a theme sets the accent and
/// tints the light and the dark surfaces; theme mode (System / Light /
/// Dark) is separate, and pure black is a switch over any theme.
///
/// Stored under `app_color_theme` as [key] and `app_pure_black` as
/// `true` / `false`. Earlier builds stored other shapes, which still
/// read here: `app_theme_mode = amoled` (pure black was a mode), and
/// `app_dark_style` (warm / graphite / midnight / black — a short-lived
/// dark-only picker; see [AppThemeChoice.fromStored]).
enum AppColorTheme {
  /// Cream paper by day, warm charcoal by night, indigo accent. Default.
  indigo,

  /// Cool blue-grey surfaces, blue accent.
  midnight,

  teal,

  /// Pink-leaning rose, kept clear of the error red.
  rose,

  amber,

  /// Neutral greys, near-black (light) / near-white (dark) accent.
  mono;

  static const AppColorTheme fallback = indigo;

  String get key => name;
}

/// The theme and the pure-black switch, as one value.
class AppThemeChoice {
  const AppThemeChoice({required this.theme, required this.pureBlack});

  static const AppThemeChoice fallback = AppThemeChoice(
    theme: AppColorTheme.fallback,
    pureBlack: false,
  );

  final AppColorTheme theme;

  /// Black pages when the app is dark; ignored in light.
  final bool pureBlack;

  /// Reads the stored rows, older shapes included. [theme] and
  /// [pureBlack] are the current keys; [legacyDarkStyle] and
  /// [legacyThemeMode] are read only where the current key was never
  /// written.
  factory AppThemeChoice.fromStored({
    String? theme,
    String? pureBlack,
    String? legacyDarkStyle,
    String? legacyThemeMode,
  }) {
    AppColorTheme? known;
    for (final t in AppColorTheme.values) {
      if (t.key == theme) known = t;
    }
    final legacyTheme = switch (legacyDarkStyle) {
      'graphite' => AppColorTheme.mono,
      'midnight' => AppColorTheme.midnight,
      _ => AppColorTheme.fallback,
    };
    return AppThemeChoice(
      theme: known ?? (theme == null ? legacyTheme : AppColorTheme.fallback),
      pureBlack: switch (pureBlack) {
        'true' => true,
        'false' => false,
        _ => legacyDarkStyle == 'black' || legacyThemeMode == 'amoled',
      },
    );
  }

  @override
  bool operator ==(Object other) =>
      other is AppThemeChoice &&
      other.theme == theme &&
      other.pureBlack == pureBlack;

  @override
  int get hashCode => Object.hash(theme, pureBlack);
}
