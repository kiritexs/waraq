// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Design tokens — the single source of truth for fonts, radii, and
// motion constants that the app theme + custom widgets share.
//
// **No app colours live here.** They moved to `app_palette.dart`
// when we abandoned `ColorScheme.fromSeed(...)` for a hand-picked
// `ColorScheme`. The old `AppColors.brandSeed` is gone — never
// re-introduce it unless you're going back to seed-derivation
// (which would un-do the warm-cream + indigo decoupling, see
// `app_palette.dart` header for the rationale).
//
// Reader theme presets live in
// `AppReaderPalette` below — those are independent from the app
// chrome and will get wired into the Reader theme preset picker
// in a future 5.x slice.
//
// Reader font names live in `AppFonts` — bundled in
// `assets/fonts/` when the Reader font picker lands.

import 'package:material_ui/material_ui.dart';

/// Reader-only background + text colors.
/// Independent of the app theme: a user can read in Sepia while the
/// rest of the app sits in Dark, etc. Will be wired into the Reader
/// theme preset picker (deferred 5.x slice).
abstract final class AppReaderPalette {
  // Light — slightly off pure white to dial back screen glare without
  // tipping into "yellowed paper". Reads as fresh book stock.
  static const Color lightBg = Color(0xFFFAF8F2);
  static const Color lightText = Color(0xFF1A1815);

  // Sepia — classic warm cream + walnut ink. Unchanged.
  static const Color sepiaBg = Color(0xFFF4ECD8);
  static const Color sepiaText = Color(0xFF5C4B37);

  // Dark — neutral charcoal, no blue/purple tint. Previously `#1C1B1F`
  // carried the Material 3 dark surface hue which read as "dim blue
  // screen" rather than "ink on dark paper". `#121212` is the true
  // OLED-safe neutral (also matches Material's recommended pure-dark
  // surface).
  static const Color darkBg = Color(0xFF121212);
  static const Color darkText = Color(0xFFE8E6E1);

  // AMOLED — pure black background for OLED power-saving.
  static const Color amoledBg = Color(0xFF000000);
  static const Color amoledText = Color(0xFFEDE9E1);
}

abstract final class AppFonts {
  // App UI font is Inter via `google_fonts` (see `app_typography.dart`).
  // Bundling it later as an asset is a perf optimisation, not a
  // dependency — Inter falls back to the platform sans on cold-start
  // network failures.

  // Reader fonts — bundled in `assets/fonts/` when the Reader
  // font picker lands. Inter doubles up: it's both an app body font
  // and a Latin reader-font option.
  static const String notoNaskhArabic = 'NotoNaskhArabic';
  static const String amiri = 'Amiri';
  static const String tajawal = 'Tajawal';
  static const String cairo = 'Cairo';

  static const String lora = 'Lora';
  static const String merriweather = 'Merriweather';
  static const String inter = 'Inter';
  static const String openSans = 'OpenSans';

  static const List<String> arabicReaderFonts = [
    notoNaskhArabic,
    amiri,
    tajawal,
    cairo,
  ];

  static const List<String> latinReaderFonts = [
    lora,
    merriweather,
    inter,
    openSans,
  ];

  // Defaults per script.
  static const String defaultArabicReaderFont = notoNaskhArabic;
  static const String defaultLatinReaderFont = lora;
}

abstract final class AppRadius {
  // Softer than vanilla M3. Cards/sheets feel less "default Material".
  // Floating nav has its own larger `nav` for the pill shape.
  static const double card = 16;
  static const double button = 12;
  static const double input = 12;
  static const double bottomSheet = 24;
  static const double nav = 28;
}

abstract final class AppMotion {
  // The nav uses 380 ms with easeOutCubic for its Salomon-style
  // morph — not these tokens, because the longer duration is
  // animation-specific. These remain as the catalogue default for
  // anywhere else that needs a sane easing.
  static const Duration short = Duration(milliseconds: 200);
  static const Duration medium = Duration(milliseconds: 300);

  static const Curve easeOut = Curves.easeOutCubic;
}

/// Tints with one meaning each, shared by every screen that shows it.
abstract final class AppTints {
  /// A picked or open row: selection mode in every list, the open
  /// category beside the Settings list. One value everywhere — four
  /// screens had drifted to two different tints.
  static Color selected(ColorScheme scheme) =>
      scheme.primary.withValues(alpha: 0.10);
}
