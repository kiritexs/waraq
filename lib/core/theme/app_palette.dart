// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Hand-crafted color palette — six colour themes (Mihon's model), each a
// light and a dark set of neutrals plus one saturated accent, and a pure
// black switch for any of them. Indigo, the default, is the original
// design: warm-cream paper and warm charcoal with an indigo accent.
//
// Direction (settled on 2026-05-18 after several iterations):
//   - LIGHT surfaces are subtly warm "raw paper" / sugar cream tones
//     so the page reads as paper not screen.
//   - DARK (2026-12-12): one near-black for page, panels and nav read
//     as a single black sheet, and Dark could not be told from AMOLED.
//     Every dark set now steps page → panel → raised → overlay, like
//     Material 3's tonal containers; see [ThemeNeutrals].
//   - THEMES (2026-12-13, user-picked): the other themes keep Indigo's
//     lightness steps and only turn the hue (OKLCH), so every theme has
//     the same contrast structure; test/core/theme/app_themes_test.dart
//     holds every theme, light, dark and pure black, to WCAG AA.
//   - The accent still ONLY appears on interactive surfaces.
//   - ACCENT is a single saturated indigo (`#6366F1`) that ONLY
//     appears on interactive surfaces: filled buttons, selected nav,
//     switch-ON, focused input border. Never as a tint on chrome.
//     The accent's cool family deliberately contrasts the warm
//     surfaces — same combination Stripe docs / Are.na / old books
//     with blue ink on cream paper use.
//   - Container variants of the accent are intentionally subtle
//     (indigo-50 light / indigo-950 dark) so selected states whisper
//     instead of shout.
//
// Why not seed-derived: `ColorScheme.fromSeed(...)` produces a
// predictable but unmistakably-M3 lavender wash where chrome and
// accent visibly share hue.  Hand-picking lets us decouple them.

import 'package:material_ui/material_ui.dart';

import 'app_color_theme.dart';

/// One theme's neutrals in one brightness, from the page up: the page,
/// then panels, then raised cards, sheets and menus.
class ThemeNeutrals {
  const ThemeNeutrals({
    required this.surface,
    required this.lowest,
    required this.low,
    required this.container,
    required this.high,
    required this.highest,
    required this.outline,
    required this.outlineVariant,
    required this.ink,
    required this.inkMuted,
  });

  /// The page.
  final Color surface;
  final Color lowest;

  /// Panels and inputs (`AppPanel`).
  final Color low;
  final Color container;

  /// Cards, sheets, menus.
  final Color high;
  final Color highest;
  final Color outline;
  final Color outlineVariant;

  /// Body text — never pure white, which glows on a dark page.
  final Color ink;
  final Color inkMuted;
}

/// One theme's accent in one brightness.
class ThemeAccent {
  const ThemeAccent({
    required this.primary,
    required this.onPrimary,
    required this.container,
    required this.onContainer,
  });

  final Color primary;

  /// Text and icons on [primary] (filled buttons).
  final Color onPrimary;

  /// Selected things: the nav's active tab, the segmented thumb.
  final Color container;
  final Color onContainer;
}

class AppPalette {
  AppPalette._();

  // ─── Neutrals ───────────────────────────────────────────────────────
  // Each step up is a visible lift (panels ~1.08:1 against the page), so
  // panels, nav and sheets separate without leaning on hairlines. The
  // top step is capped by the accent: on every set the accent still
  // reads at 4.5:1 on `highest`.

  /// Cream paper — the original light theme.
  static const ThemeNeutrals indigoLight = ThemeNeutrals(
    surface: Color(0xFFFBF8F1),
    lowest: Color(0xFFFBF8F1),
    low: Color(0xFFF4F1E8),
    container: Color(0xFFF4F1E8),
    high: Color(0xFFFFFEFA),
    highest: Color(0xFFFFFEFA),
    outline: Color(0xFFE6E2D7),
    outlineVariant: Color(0xFFEEEBE2),
    ink: Color(0xFF1A1813),
    inkMuted: Color(0xFF6F6A5E),
  );

  /// Warm charcoal, warm white ink.
  static const ThemeNeutrals indigoDark = ThemeNeutrals(
    surface: Color(0xFF161513),
    lowest: Color(0xFF161513),
    low: Color(0xFF1E1D1A),
    container: Color(0xFF23211E),
    high: Color(0xFF2A2825),
    highest: Color(0xFF302D29),
    outline: Color(0xFF3D3A35),
    outlineVariant: Color(0xFF2C2A26),
    ink: Color(0xFFF2EFE8),
    inkMuted: Color(0xFFA9A49A),
  );

  /// Cool blue-white.
  static const ThemeNeutrals midnightLight = ThemeNeutrals(
    surface: Color(0xFFF5F8FE),
    lowest: Color(0xFFF5F8FE),
    low: Color(0xFFEDF1F8),
    container: Color(0xFFEDF1F8),
    high: Color(0xFFFCFEFF),
    highest: Color(0xFFFCFEFF),
    outline: Color(0xFFDEE2EB),
    outlineVariant: Color(0xFFE7EBF2),
    ink: Color(0xFF16181C),
    inkMuted: Color(0xFF666B74),
  );

  /// Blue-slate.
  static const ThemeNeutrals midnightDark = ThemeNeutrals(
    surface: Color(0xFF0F1117),
    lowest: Color(0xFF0F1117),
    low: Color(0xFF161922),
    container: Color(0xFF1B1F29),
    high: Color(0xFF222634),
    highest: Color(0xFF282D3B),
    outline: Color(0xFF343A4C),
    outlineVariant: Color(0xFF252A37),
    ink: Color(0xFFF1F3F8),
    inkMuted: Color(0xFF9EA5B8),
  );

  /// Green-tinted white.
  static const ThemeNeutrals tealLight = ThemeNeutrals(
    surface: Color(0xFFF3FAF9),
    lowest: Color(0xFFF3FAF9),
    low: Color(0xFFEAF3F2),
    container: Color(0xFFEAF3F2),
    high: Color(0xFFFBFFFE),
    highest: Color(0xFFFBFFFE),
    outline: Color(0xFFDAE5E3),
    outlineVariant: Color(0xFFE4EDEC),
    ink: Color(0xFF141919),
    inkMuted: Color(0xFF616D6B),
  );

  /// Green-tinted charcoal.
  static const ThemeNeutrals tealDark = ThemeNeutrals(
    surface: Color(0xFF131615),
    lowest: Color(0xFF131615),
    low: Color(0xFF1A1E1D),
    container: Color(0xFF1E2222),
    high: Color(0xFF252929),
    highest: Color(0xFF292F2E),
    outline: Color(0xFF353C3B),
    outlineVariant: Color(0xFF262C2B),
    ink: Color(0xFFE8F2F0),
    inkMuted: Color(0xFF9BA8A6),
  );

  /// Pink-tinted white.
  static const ThemeNeutrals roseLight = ThemeNeutrals(
    surface: Color(0xFFFDF6F9),
    lowest: Color(0xFFFDF6F9),
    low: Color(0xFFF7EFF2),
    container: Color(0xFFF7EFF2),
    high: Color(0xFFFFFDFE),
    highest: Color(0xFFFFFDFE),
    outline: Color(0xFFE9DFE3),
    outlineVariant: Color(0xFFF1E9EC),
    ink: Color(0xFF1B1719),
    inkMuted: Color(0xFF72676C),
  );

  /// Pink-tinted charcoal.
  static const ThemeNeutrals roseDark = ThemeNeutrals(
    surface: Color(0xFF171415),
    lowest: Color(0xFF171415),
    low: Color(0xFF1F1C1D),
    container: Color(0xFF242022),
    high: Color(0xFF2B2729),
    highest: Color(0xFF312C2E),
    outline: Color(0xFF3F383B),
    outlineVariant: Color(0xFF2D292B),
    ink: Color(0xFFF5EDF0),
    inkMuted: Color(0xFFADA1A6),
  );

  /// Warm paper, a touch more yellow than Indigo's.
  static const ThemeNeutrals amberLight = ThemeNeutrals(
    surface: Color(0xFFFCF8F1),
    lowest: Color(0xFFFCF8F1),
    low: Color(0xFFF6F0E8),
    container: Color(0xFFF6F0E8),
    high: Color(0xFFFFFEFA),
    highest: Color(0xFFFFFEFA),
    outline: Color(0xFFE8E1D7),
    outlineVariant: Color(0xFFF0EAE2),
    ink: Color(0xFF1B1813),
    inkMuted: Color(0xFF70695E),
  );

  /// Warm charcoal.
  static const ThemeNeutrals amberDark = ThemeNeutrals(
    surface: Color(0xFF161513),
    lowest: Color(0xFF161513),
    low: Color(0xFF1F1D1A),
    container: Color(0xFF23211E),
    high: Color(0xFF2A2825),
    highest: Color(0xFF302D29),
    outline: Color(0xFF3D3A35),
    outlineVariant: Color(0xFF2C2A26),
    ink: Color(0xFFF3EFE8),
    inkMuted: Color(0xFFAAA49A),
  );

  /// Neutral grey-white.
  static const ThemeNeutrals monoLight = ThemeNeutrals(
    surface: Color(0xFFF8F8F8),
    lowest: Color(0xFFF8F8F8),
    low: Color(0xFFF1F1F1),
    container: Color(0xFFF1F1F1),
    high: Color(0xFFFEFEFE),
    highest: Color(0xFFFEFEFE),
    outline: Color(0xFFE2E2E2),
    outlineVariant: Color(0xFFEBEBEB),
    ink: Color(0xFF181818),
    inkMuted: Color(0xFF6A6A6A),
  );

  /// Neutral graphite (Tailwind zinc).
  static const ThemeNeutrals monoDark = ThemeNeutrals(
    surface: Color(0xFF131315),
    lowest: Color(0xFF131315),
    low: Color(0xFF1B1B1E),
    container: Color(0xFF202024),
    high: Color(0xFF27272B),
    highest: Color(0xFF2D2D32),
    outline: Color(0xFF3A3A40),
    outlineVariant: Color(0xFF2A2A2F),
    ink: Color(0xFFF4F4F5),
    inkMuted: Color(0xFFA1A1AA),
  );

  /// Pure black page for OLED, for any theme. Panels, the nav and sheets
  /// keep a small lift — content scrolls behind them, and pure black
  /// there loses their edges (Mihon's AMOLED theme does the same:
  /// #0C0C0C / #131313 / #1B1B1B).
  static const ThemeNeutrals black = ThemeNeutrals(
    surface: Color(0xFF000000),
    lowest: Color(0xFF000000),
    low: Color(0xFF0C0C0C),
    container: Color(0xFF0C0C0C),
    high: Color(0xFF131313),
    highest: Color(0xFF1B1B1B),
    outline: Color(0xFF2A2A2A),
    outlineVariant: Color(0xFF1F1F1F),
    ink: Color(0xFFFAFAFA),
    inkMuted: Color(0xFFA1A1AA),
  );

  // ─── Accents ────────────────────────────────────────────────────────
  // Light accents are the -600/-700 step of their Tailwind ramp — white
  // text on them clears 4.5:1, and so do they as text on every light
  // surface (indigo-500 measured 4.47:1, so indigo is -600). Dark
  // accents are the -400 step, with the -950 step as text on them.

  static const ThemeAccent indigoLightAccent = ThemeAccent(
    primary: Color(0xFF4F46E5), // indigo-600
    onPrimary: Color(0xFFFFFFFF),
    container: Color(0xFFEEF2FF),
    onContainer: Color(0xFF312E81),
  );
  static const ThemeAccent indigoDarkAccent = ThemeAccent(
    primary: Color(0xFF818CF8), // indigo-400
    onPrimary: Color(0xFF1E1B4B),
    container: Color(0xFF1E1B4B),
    onContainer: Color(0xFFC7D2FE),
  );
  static const ThemeAccent midnightLightAccent = ThemeAccent(
    primary: Color(0xFF2563EB), // blue-600
    onPrimary: Color(0xFFFFFFFF),
    container: Color(0xFFDBEAFE),
    onContainer: Color(0xFF1E3A8A),
  );
  static const ThemeAccent midnightDarkAccent = ThemeAccent(
    primary: Color(0xFF60A5FA), // blue-400
    onPrimary: Color(0xFF172554),
    container: Color(0xFF172554),
    onContainer: Color(0xFFBFDBFE),
  );
  static const ThemeAccent tealLightAccent = ThemeAccent(
    primary: Color(0xFF0F766E), // teal-700
    onPrimary: Color(0xFFFFFFFF),
    container: Color(0xFFCCFBF1),
    onContainer: Color(0xFF134E4A),
  );
  static const ThemeAccent tealDarkAccent = ThemeAccent(
    primary: Color(0xFF2DD4BF), // teal-400
    onPrimary: Color(0xFF042F2E),
    container: Color(0xFF042F2E),
    onContainer: Color(0xFF99F6E4),
  );
  // Pink-700, not rose: rose-700 sits next to the error red, and a
  // destructive button must not look like an ordinary one.
  static const ThemeAccent roseLightAccent = ThemeAccent(
    primary: Color(0xFFBE185D),
    onPrimary: Color(0xFFFFFFFF),
    container: Color(0xFFFCE7F3),
    onContainer: Color(0xFF831843),
  );
  static const ThemeAccent roseDarkAccent = ThemeAccent(
    primary: Color(0xFFF472B6), // pink-400
    onPrimary: Color(0xFF500724),
    container: Color(0xFF500724),
    onContainer: Color(0xFFFBCFE8),
  );
  // Between amber-700 and -800: amber-700 (#B45309) read 4.44:1 on the
  // light panel.
  static const ThemeAccent amberLightAccent = ThemeAccent(
    primary: Color(0xFFA84D08),
    onPrimary: Color(0xFFFFFFFF),
    container: Color(0xFFFEF3C7),
    onContainer: Color(0xFF78350F),
  );
  static const ThemeAccent amberDarkAccent = ThemeAccent(
    primary: Color(0xFFFBBF24), // amber-400
    onPrimary: Color(0xFF451A03),
    container: Color(0xFF451A03),
    onContainer: Color(0xFFFDE68A),
  );
  static const ThemeAccent monoLightAccent = ThemeAccent(
    primary: Color(0xFF27272A), // zinc-800
    onPrimary: Color(0xFFFFFFFF),
    container: Color(0xFFE4E4E7),
    onContainer: Color(0xFF18181B),
  );
  static const ThemeAccent monoDarkAccent = ThemeAccent(
    primary: Color(0xFFE4E4E7), // zinc-200
    onPrimary: Color(0xFF18181B),
    container: Color(0xFF3F3F46),
    onContainer: Color(0xFFF4F4F5),
  );

  static ({ThemeNeutrals light, ThemeNeutrals dark}) neutralsOf(
    AppColorTheme theme,
  ) => switch (theme) {
    AppColorTheme.indigo => (light: indigoLight, dark: indigoDark),
    AppColorTheme.midnight => (light: midnightLight, dark: midnightDark),
    AppColorTheme.teal => (light: tealLight, dark: tealDark),
    AppColorTheme.rose => (light: roseLight, dark: roseDark),
    AppColorTheme.amber => (light: amberLight, dark: amberDark),
    AppColorTheme.mono => (light: monoLight, dark: monoDark),
  };

  static ({ThemeAccent light, ThemeAccent dark}) accentOf(
    AppColorTheme theme,
  ) => switch (theme) {
    AppColorTheme.indigo => (light: indigoLightAccent, dark: indigoDarkAccent),
    AppColorTheme.midnight => (
      light: midnightLightAccent,
      dark: midnightDarkAccent,
    ),
    AppColorTheme.teal => (light: tealLightAccent, dark: tealDarkAccent),
    AppColorTheme.rose => (light: roseLightAccent, dark: roseDarkAccent),
    AppColorTheme.amber => (light: amberLightAccent, dark: amberDarkAccent),
    AppColorTheme.mono => (light: monoLightAccent, dark: monoDarkAccent),
  };

  // ─── Semantic colors ────────────────────────────────────────────────
  // Shared by every theme — error is a refined red, not screaming M3 red.
  static const Color error = Color(0xFFDC2626);
  static const Color errorBright = Color(0xFFF87171);
  static const Color errorContainerLight = Color(0xFFFEE2E2);
  static const Color errorContainerDark = Color(0xFF450A0A);
  static const Color onErrorContainerLight = Color(0xFF7F1D1D);
  static const Color onErrorContainerDark = Color(0xFFFECACA);

  // The light theme's inverse surface (toasts): a near-black card, the
  // same in every theme.
  static const Color _lightInverseSurface = Color(0xFF0A0A0A);
  static const Color _lightInverseInk = Color(0xFFFAFAFA);

  // ─── ColorScheme builders ───────────────────────────────────────────

  static ColorScheme light([AppColorTheme theme = AppColorTheme.fallback]) {
    final n = neutralsOf(theme).light;
    final a = accentOf(theme).light;
    return ColorScheme(
      brightness: Brightness.light,
      primary: a.primary,
      onPrimary: a.onPrimary,
      primaryContainer: a.container,
      onPrimaryContainer: a.onContainer,
      secondary: a.primary,
      onSecondary: a.onPrimary,
      secondaryContainer: a.container,
      onSecondaryContainer: a.onContainer,
      tertiary: n.inkMuted,
      onTertiary: n.surface,
      tertiaryContainer: n.low,
      onTertiaryContainer: n.ink,
      error: error,
      onError: const Color(0xFFFFFFFF),
      errorContainer: errorContainerLight,
      onErrorContainer: onErrorContainerLight,
      surface: n.surface,
      onSurface: n.ink,
      onSurfaceVariant: n.inkMuted,
      surfaceContainerLowest: n.lowest,
      surfaceContainerLow: n.low,
      surfaceContainer: n.container,
      surfaceContainerHigh: n.high,
      surfaceContainerHighest: n.highest,
      outline: n.outline,
      outlineVariant: n.outlineVariant,
      inverseSurface: _lightInverseSurface,
      onInverseSurface: _lightInverseInk,
      inversePrimary: accentOf(theme).dark.primary,
      shadow: const Color(0x0F000000),
      scrim: const Color(0x66000000),
      surfaceTint: const Color(0x00000000),
    );
  }

  /// [pureBlack] swaps the theme's dark neutrals for [black]; the accent
  /// stays the theme's.
  static ColorScheme dark([
    AppColorTheme theme = AppColorTheme.fallback,
    bool pureBlack = false,
  ]) {
    final n = pureBlack ? black : neutralsOf(theme).dark;
    final a = accentOf(theme).dark;
    final day = neutralsOf(theme).light;
    return ColorScheme(
      brightness: Brightness.dark,
      primary: a.primary,
      onPrimary: a.onPrimary,
      primaryContainer: a.container,
      onPrimaryContainer: a.onContainer,
      secondary: a.primary,
      onSecondary: a.onPrimary,
      secondaryContainer: a.container,
      onSecondaryContainer: a.onContainer,
      tertiary: n.inkMuted,
      onTertiary: n.surface,
      tertiaryContainer: n.high,
      onTertiaryContainer: n.ink,
      error: errorBright,
      onError: const Color(0xFF450A0A),
      errorContainer: errorContainerDark,
      onErrorContainer: onErrorContainerDark,
      surface: n.surface,
      onSurface: n.ink,
      onSurfaceVariant: n.inkMuted,
      surfaceContainerLowest: n.lowest,
      surfaceContainerLow: n.low,
      surfaceContainer: n.container,
      surfaceContainerHigh: n.high,
      surfaceContainerHighest: n.highest,
      outline: n.outline,
      outlineVariant: n.outlineVariant,
      inverseSurface: day.surface,
      onInverseSurface: day.ink,
      inversePrimary: accentOf(theme).light.primary,
      shadow: const Color(0x40000000),
      scrim: const Color(0xAA000000),
      surfaceTint: const Color(0x00000000),
    );
  }
}
