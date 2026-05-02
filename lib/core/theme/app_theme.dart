// App-shell theme builders. NOT the reader theme — that's its own system
// (ARCHITECTURE.md §17.1). Three variants here: light, dark, AMOLED black.
// All three derive their palette from the brand seed via Material 3's
// `ColorScheme.fromSeed`, then apply modern-flat token overrides (§17.9).

import 'package:flutter/material.dart';

import 'theme_tokens.dart';

/// Light variant — bright environments.
ThemeData buildLightTheme() => _build(brightness: Brightness.light);

/// Dark variant — Material 3 near-black surfaces, `#1A1112`.
ThemeData buildDarkTheme() => _build(brightness: Brightness.dark);

/// AMOLED Black — dark variant with `surface` and `background`
/// overridden to pure `#000000`. Saves OLED power; visually striking.
/// See ARCHITECTURE.md §17.3.
ThemeData buildAmoledTheme() {
  final dark = _build(brightness: Brightness.dark);
  return dark.copyWith(
    scaffoldBackgroundColor: Colors.black,
    colorScheme: dark.colorScheme.copyWith(surface: Colors.black),
  );
}

ThemeData _build({required Brightness brightness}) {
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.brandSeed,
    brightness: brightness,
  );

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,

    // ─── Modern-flat token overrides (ARCHITECTURE.md §17.9) ──────
    cardTheme: CardThemeData(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.card),
        side: BorderSide(color: scheme.outline.withValues(alpha: 0.2)),
      ),
    ),
    appBarTheme: const AppBarTheme(
      elevation: 0,
      scrolledUnderElevation: 1,
      surfaceTintColor: Colors.transparent,
      centerTitle: false,
    ),
    dividerTheme: const DividerThemeData(thickness: 0.5, space: 0),
    inputDecorationTheme: InputDecorationTheme(
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.input),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.button),
        ),
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppRadius.bottomSheet),
        ),
      ),
    ),
  );
}
