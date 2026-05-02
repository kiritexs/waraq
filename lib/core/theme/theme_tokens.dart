// Design tokens. The single source of truth for colors, fonts, and other
// constants used by the theme system.
//
// Brand seed comes from ARCHITECTURE.md §17.2. Reader preset hex values
// come from §17.5. Font names from §17.6. Bundle the actual .ttf files
// in `assets/fonts/` in Phase 3.

import 'package:flutter/material.dart';

abstract final class AppColors {
  // Brand seed (§17.2). Dusty rose / muted brick. Material 3 derives the
  // full palette from this via `ColorScheme.fromSeed`.
  static const Color brandSeed = Color(0xFFA4525B);

  // Reader preset hex values (§17.5). Reader theme is INDEPENDENT of the
  // app theme — these are not used by `app_theme.dart`. Will be wired
  // into a `ReaderTheme` model in Phase 3.
  static const Color readerLightBg = Color(0xFFFFFFFF);
  static const Color readerLightText = Color(0xFF1C1B1F);

  static const Color readerSepiaBg = Color(0xFFF4ECD8);
  static const Color readerSepiaText = Color(0xFF5C4B37);

  static const Color readerDarkBg = Color(0xFF1C1B1F);
  static const Color readerDarkText = Color(0xFFE6E1E5);

  static const Color readerAmoledBg = Color(0xFF000000);
  static const Color readerAmoledText = Color(0xFFE6E1E5);
}

abstract final class AppFonts {
  // App UI fonts: system default per platform (§17.6). Not enumerated
  // because we don't bundle them — Flutter falls back to platform default
  // (San Francisco on iOS/macOS, Roboto on Android, Segoe UI on Windows).

  // Reader fonts (§17.6) — bundled in assets/fonts/ in Phase 3.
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

  // Defaults per script (§17.6).
  static const String defaultArabicReaderFont = notoNaskhArabic;
  static const String defaultLatinReaderFont = lora;
}

abstract final class AppRadius {
  // Consistent corner radius from §17.9 modern-flat token spec.
  static const double card = 8;
  static const double button = 8;
  static const double input = 8;
  static const double bottomSheet = 16;
}

abstract final class AppMotion {
  // Animation philosophy from §17.9. 200 ms ease-out as the default.
  static const Duration short = Duration(milliseconds: 200);
  static const Duration medium = Duration(milliseconds: 300);

  static const Curve easeOut = Curves.easeOutCubic;
}
