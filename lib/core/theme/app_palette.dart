// Hand-crafted color palette — warm-cream surfaces (light) /
// near-black surfaces (dark) + a single saturated indigo accent.
//
// Direction (settled on 2026-05-18 after several iterations):
//   - LIGHT surfaces are subtly warm "raw paper" / sugar cream tones
//     so the page reads as paper not screen. Dark surfaces are
//     Tailwind-neutral near-black.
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

class AppPalette {
  AppPalette._();

  // ─── Warm-cream neutrals — light (2026-05-18, "sugar" pass) ────────
  // Subtly red-shifted off-whites — clearly warmer than pure white
  // so the page reads as paper, not screen. Still neutral enough that
  // the cool indigo accent doesn't clash (indigo + cream is a classic
  // editorial combo — see Stripe docs, Are.na, old book design).
  //
  // Earlier iteration used `#FBF9F4` PLUS a warm bronze accent — that
  // failed because surface + accent shared the same warm family. Now
  // the warmth lives ONLY in the chrome; the accent stays cool. The
  // two color families create deliberate contrast.
  static const Color lightSurface = Color(0xFFFBF8F1); // sugar / raw paper
  static const Color lightSurfaceLow = Color(0xFFF4F1E8); // sunken panel
  static const Color lightSurfaceHigh = Color(
    0xFFFFFEFA,
  ); // raised, barely tinted
  static const Color lightOutline = Color(0xFFE6E2D7); // warm hair border
  static const Color lightOutlineVariant = Color(0xFFEEEBE2); // warm hairline
  static const Color lightInk = Color(0xFF1A1813); // soft black, slightly warm
  static const Color lightInkMuted = Color(0xFF6F6A5E); // warm muted

  // ─── Cool neutrals — dark ───────────────────────────────────────────
  // Tailwind: neutral-950 / 900 / 800 / 600 / 400 / 50.
  static const Color darkSurface = Color(0xFF0A0A0A); // app bg
  static const Color darkSurfaceLow = Color(0xFF0A0A0A); // panels
  static const Color darkSurfaceHigh = Color(0xFF171717); // raised
  static const Color darkOutline = Color(0xFF2A2A2A);
  static const Color darkOutlineVariant = Color(0xFF1F1F1F);
  static const Color darkInk = Color(0xFFFAFAFA);
  static const Color darkInkMuted = Color(0xFFA1A1AA);

  // ─── Accent: indigo ─────────────────────────────────────────────────
  // Single hue. Slightly brighter in dark mode for contrast against
  // the near-black surface.
  // indigo-600, not indigo-500. #6366F1 measured 4.47:1 for white-on-accent
  // (every FilledButton) and 4.21:1 for accent-as-text — both under the
  // WCAG AA 4.5:1 floor. One step down the same Tailwind ramp clears it at
  // 6.29:1 and 5.93:1 with the hue identity intact, and lands nearer iOS
  // systemIndigo. Dark mode's indigoBright already passes on near-black.
  static const Color indigo = Color(0xFF4F46E5); // light primary
  static const Color indigoBright = Color(0xFF818CF8); // dark primary
  static const Color indigoContainerLight = Color(0xFFEEF2FF); // indigo-50
  static const Color indigoContainerDark = Color(0xFF1E1B4B); // indigo-950
  static const Color onIndigo = Color(0xFFFFFFFF);
  static const Color onIndigoContainerLight = Color(0xFF312E81); // indigo-900
  static const Color onIndigoContainerDark = Color(0xFFC7D2FE); // indigo-200

  // ─── Semantic colors ────────────────────────────────────────────────
  // Calibrated to coexist with the neutral palette — error is a
  // refined rose, not screaming M3 red.
  static const Color error = Color(0xFFDC2626);
  static const Color errorBright = Color(0xFFF87171);
  static const Color errorContainerLight = Color(0xFFFEE2E2);
  static const Color errorContainerDark = Color(0xFF450A0A);
  static const Color onErrorContainerLight = Color(0xFF7F1D1D);
  static const Color onErrorContainerDark = Color(0xFFFECACA);

  // ─── ColorScheme builders ───────────────────────────────────────────

  static ColorScheme light() {
    return const ColorScheme(
      brightness: Brightness.light,
      primary: indigo,
      onPrimary: onIndigo,
      primaryContainer: indigoContainerLight,
      onPrimaryContainer: onIndigoContainerLight,
      secondary: indigo,
      onSecondary: onIndigo,
      secondaryContainer: indigoContainerLight,
      onSecondaryContainer: onIndigoContainerLight,
      tertiary: lightInkMuted,
      onTertiary: lightSurface,
      tertiaryContainer: lightSurfaceLow,
      onTertiaryContainer: lightInk,
      error: error,
      onError: onIndigo,
      errorContainer: errorContainerLight,
      onErrorContainer: onErrorContainerLight,
      surface: lightSurface,
      onSurface: lightInk,
      onSurfaceVariant: lightInkMuted,
      surfaceContainerLowest: lightSurface,
      surfaceContainerLow: lightSurfaceLow,
      surfaceContainer: lightSurfaceLow,
      surfaceContainerHigh: lightSurfaceHigh,
      surfaceContainerHighest: lightSurfaceHigh,
      outline: lightOutline,
      outlineVariant: lightOutlineVariant,
      inverseSurface: darkSurface,
      onInverseSurface: darkInk,
      inversePrimary: indigoBright,
      shadow: Color(0x0F000000),
      scrim: Color(0x66000000),
      surfaceTint: Color(0x00000000),
    );
  }

  static ColorScheme dark() {
    return const ColorScheme(
      brightness: Brightness.dark,
      primary: indigoBright,
      onPrimary: Color(0xFF1E1B4B),
      primaryContainer: indigoContainerDark,
      onPrimaryContainer: onIndigoContainerDark,
      secondary: indigoBright,
      onSecondary: Color(0xFF1E1B4B),
      secondaryContainer: indigoContainerDark,
      onSecondaryContainer: onIndigoContainerDark,
      tertiary: darkInkMuted,
      onTertiary: darkSurface,
      tertiaryContainer: darkSurfaceHigh,
      onTertiaryContainer: darkInk,
      error: errorBright,
      onError: Color(0xFF450A0A),
      errorContainer: errorContainerDark,
      onErrorContainer: onErrorContainerDark,
      surface: darkSurface,
      onSurface: darkInk,
      onSurfaceVariant: darkInkMuted,
      surfaceContainerLowest: darkSurfaceLow,
      surfaceContainerLow: darkSurfaceLow,
      surfaceContainer: darkSurface,
      surfaceContainerHigh: darkSurfaceHigh,
      surfaceContainerHighest: darkSurfaceHigh,
      outline: darkOutline,
      outlineVariant: darkOutlineVariant,
      inverseSurface: lightSurface,
      onInverseSurface: lightInk,
      inversePrimary: indigo,
      shadow: Color(0x40000000),
      scrim: Color(0xAA000000),
      surfaceTint: Color(0x00000000),
    );
  }
}
