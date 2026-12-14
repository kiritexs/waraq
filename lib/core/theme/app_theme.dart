// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Hand-crafted app theme — light, dark, AMOLED.
//
// What's different from vanilla Material 3:
//   - `ColorScheme` is HAND-PICKED via `AppPalette` instead of
//     `ColorScheme.fromSeed`. Surfaces are warm-cream neutrals in
//     light mode, near-black in dark; the indigo accent lives in a
//     different colour family so chrome never reads as a tinted
//     wash of the accent (Linear / Stripe / Notion approach).
//   - Typography is Inter only (see `app_typography.dart`) — weight
//     + tracking carry hierarchy. Lora was tried as a serif headline
//     pair and dropped (read as "literary blog" not "premium product").
//   - `surfaceTint` is killed across every surface (AppBar, Card,
//     BottomSheet) so scrolled-under states don't shift the colour.
//   - Buttons are visually flatter, less rounded than M3 defaults —
//     12dp radius, no elevation, slightly more horizontal padding.
//   - AMOLED variant pushes `surface` to pure black on top of the
//     dark palette — keeps the indigo accent visible but maximises
//     OLED power savings.

import 'package:material_ui/material_ui.dart';

import '../platform/platform_style.dart';
import 'app_palette.dart';
import 'app_color_theme.dart';
import 'app_typography.dart';
import 'theme_tokens.dart';

// `platform` selects the TYPE SCALE (system font + 17pt on iOS) and is
// also handed to ThemeData so `Theme.of(context).platform` — which every
// adaptive widget branches on — stays consistent with it. Defaults to the
// real running platform; tests pass it explicitly.
ThemeData buildLightTheme({
  AppColorTheme theme = AppColorTheme.fallback,
  TargetPlatform? platform,
}) => _build(AppPalette.light(theme), platform: platform);

/// The dark theme of [theme]; [pureBlack] swaps its surfaces for black.
/// Every theme shares the component themes — only colours differ.
ThemeData buildDarkTheme({
  AppColorTheme theme = AppColorTheme.fallback,
  bool pureBlack = false,
  TargetPlatform? platform,
}) => _build(AppPalette.dark(theme, pureBlack), platform: platform);

ThemeData _build(ColorScheme scheme, {TargetPlatform? platform}) {
  final resolved = platform ?? stylePlatform;
  final textTheme = AppTypography.build(scheme, platform: resolved);
  return ThemeData(
    useMaterial3: true,
    platform: resolved,
    brightness: scheme.brightness,
    colorScheme: scheme,
    textTheme: textTheme,
    primaryTextTheme: textTheme,
    scaffoldBackgroundColor: scheme.surface,
    canvasColor: scheme.surface,

    // ─── Cards ───────────────────────────────────────────────────
    // Editorial cards: flat, subtle border instead of shadow,
    // surfaceTint disabled so they don't tint lavender on scroll.
    cardTheme: CardThemeData(
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      color: scheme.surfaceContainerHigh,
      shadowColor: Colors.transparent,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.card),
        side: BorderSide(color: scheme.outlineVariant),
      ),
    ),

    // ─── AppBar ──────────────────────────────────────────────────
    // Borderless, no surfaceTint, no elevation shift on scroll —
    // gives the screen a clean single-surface feel.
    appBarTheme: AppBarTheme(
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
      backgroundColor: scheme.surface,
      foregroundColor: scheme.onSurface,
      centerTitle: false,
      titleSpacing: 20,
      titleTextStyle: textTheme.titleLarge?.copyWith(fontSize: 22),
      iconTheme: IconThemeData(color: scheme.onSurface),
      actionsIconTheme: IconThemeData(color: scheme.onSurfaceVariant),
    ),

    // ─── Dividers ────────────────────────────────────────────────
    dividerTheme: DividerThemeData(
      thickness: 0.5,
      space: 0,
      color: scheme.outlineVariant,
    ),

    // ─── Input fields ────────────────────────────────────────────
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: scheme.surfaceContainerLow,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.input),
        borderSide: BorderSide(color: scheme.outline),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.input),
        borderSide: BorderSide(color: scheme.outlineVariant),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.input),
        borderSide: BorderSide(color: scheme.primary, width: 1.5),
      ),
      hintStyle: textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
    ),

    // ─── Buttons ─────────────────────────────────────────────────
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.button),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        textStyle: textTheme.labelLarge,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.button),
        ),
        side: BorderSide(color: scheme.outline),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
        textStyle: textTheme.labelLarge,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.button),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        textStyle: textTheme.labelLarge,
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(foregroundColor: scheme.onSurfaceVariant),
    ),

    // ─── Sheets / dialogs ────────────────────────────────────────
    bottomSheetTheme: BottomSheetThemeData(
      surfaceTintColor: Colors.transparent,
      backgroundColor: scheme.surfaceContainerHigh,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppRadius.bottomSheet),
        ),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: scheme.surfaceContainerHigh,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.bottomSheet),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      titleTextStyle: textTheme.titleLarge,
      contentTextStyle: textTheme.bodyMedium,
    ),

    // ─── Switches / chips / list tiles ───────────────────────────
    // Off = an outlined track with a muted thumb, both `onSurfaceVariant`
    // (~4.9:1 on the light panel, ~8:1 in dark). The hairline `outline` /
    // `outlineVariant` it used before measured 1.1-1.4:1 — an "off"
    // switch looked disabled, below WCAG's 3:1 for a control.
    switchTheme: SwitchThemeData(
      // Disabled first, on M3's values, so a disabled switch never reads
      // as an enabled "off" one now that "off" is clearly visible.
      thumbColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.disabled)) {
          return states.contains(WidgetState.selected)
              ? scheme.surface
              : scheme.onSurface.withValues(alpha: 0.38);
        }
        if (states.contains(WidgetState.selected)) return scheme.onPrimary;
        return scheme.onSurfaceVariant;
      }),
      trackColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.disabled)) {
          return states.contains(WidgetState.selected)
              ? scheme.onSurface.withValues(alpha: 0.12)
              : scheme.surfaceContainerLow;
        }
        if (states.contains(WidgetState.selected)) return scheme.primary;
        return scheme.surfaceContainerLow;
      }),
      trackOutlineColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return Colors.transparent;
        }
        if (states.contains(WidgetState.disabled)) {
          return scheme.onSurface.withValues(alpha: 0.12);
        }
        return scheme.onSurfaceVariant;
      }),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: scheme.surfaceContainerLow,
      side: BorderSide(color: scheme.outlineVariant),
      labelStyle: textTheme.labelMedium,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.button),
      ),
    ),
    listTileTheme: ListTileThemeData(
      iconColor: scheme.onSurfaceVariant,
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
      titleTextStyle: textTheme.bodyLarge,
      subtitleTextStyle: textTheme.bodySmall,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(0)),
    ),

    // ─── Snackbar ────────────────────────────────────────────────
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: scheme.inverseSurface,
      contentTextStyle: textTheme.bodyMedium?.copyWith(
        color: scheme.onInverseSurface,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.button),
      ),
      elevation: 0,
    ),

    // ─── Navigation (stock NavigationBar — kept reasonable for any
    //     leftover use; the real nav is FloatingBottomNav.)
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: scheme.surface,
      indicatorColor: scheme.primaryContainer,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      labelTextStyle: WidgetStateProperty.all(textTheme.labelSmall),
    ),
    navigationRailTheme: NavigationRailThemeData(
      backgroundColor: scheme.surface,
      indicatorColor: scheme.primaryContainer,
      selectedIconTheme: IconThemeData(color: scheme.onPrimaryContainer),
      unselectedIconTheme: IconThemeData(color: scheme.onSurfaceVariant),
      selectedLabelTextStyle: textTheme.labelMedium?.copyWith(
        color: scheme.onSurface,
        fontWeight: FontWeight.w600,
      ),
      unselectedLabelTextStyle: textTheme.labelMedium?.copyWith(
        color: scheme.onSurfaceVariant,
      ),
    ),
  );
}
