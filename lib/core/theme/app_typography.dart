// Hand-tuned text theme — Inter only.
//
// Previous iteration paired Lora (serif) for headlines + Inter (sans)
// for body — the serif read as "literary blog" rather than "premium
// product". Linear / Vercel / Stripe / Notion all stick to a single
// sans family and let WEIGHT do the hierarchy. This file follows that
// convention.
//
// `google_fonts` downloads the .ttf at first use; on network failure
// it falls back to the platform default (San Francisco / Roboto /
// Segoe). Cold start never breaks because of a missing network.
//
// Sizes / weights / tracking picked from Tailwind's UI scale + Linear's
// design-system docs — proven across thousands of premium products.

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AppTypography {
  AppTypography._();

  static TextTheme build(ColorScheme scheme) {
    final base = GoogleFonts.interTextTheme();
    return TextTheme(
      // Display / headlines — heavy weight, tight tracking, large.
      displayLarge: base.displayLarge?.copyWith(
        color: scheme.onSurface,
        fontWeight: FontWeight.w700,
        letterSpacing: -1.2,
      ),
      displayMedium: base.displayMedium?.copyWith(
        color: scheme.onSurface,
        fontWeight: FontWeight.w700,
        letterSpacing: -1.0,
      ),
      displaySmall: base.displaySmall?.copyWith(
        color: scheme.onSurface,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.8,
      ),
      headlineLarge: base.headlineLarge?.copyWith(
        color: scheme.onSurface,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.6,
      ),
      headlineMedium: base.headlineMedium?.copyWith(
        color: scheme.onSurface,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.4,
      ),
      headlineSmall: base.headlineSmall?.copyWith(
        color: scheme.onSurface,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.3,
      ),

      // Titles — medium-bold for AppBars + section headings.
      titleLarge: base.titleLarge?.copyWith(
        color: scheme.onSurface,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.3,
        fontSize: 20,
      ),
      titleMedium: base.titleMedium?.copyWith(
        color: scheme.onSurface,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.15,
      ),
      titleSmall: base.titleSmall?.copyWith(
        color: scheme.onSurface,
        fontWeight: FontWeight.w600,
      ),

      // Body — regular for reading, generous line-height.
      bodyLarge: base.bodyLarge?.copyWith(
        color: scheme.onSurface,
        fontWeight: FontWeight.w400,
        height: 1.5,
      ),
      bodyMedium: base.bodyMedium?.copyWith(
        color: scheme.onSurface,
        fontWeight: FontWeight.w400,
        height: 1.5,
      ),
      bodySmall: base.bodySmall?.copyWith(
        color: scheme.onSurfaceVariant,
        fontWeight: FontWeight.w400,
        height: 1.4,
      ),

      // Labels — UI text on buttons / chips / section caps.
      labelLarge: base.labelLarge?.copyWith(
        color: scheme.onSurface,
        fontWeight: FontWeight.w600,
        letterSpacing: 0,
      ),
      labelMedium: base.labelMedium?.copyWith(
        color: scheme.onSurfaceVariant,
        fontWeight: FontWeight.w500,
      ),
      // Section caps: all-caps + wide tracking — Notion / Linear's
      // signature treatment for section headers in settings panels.
      labelSmall: base.labelSmall?.copyWith(
        color: scheme.onSurfaceVariant,
        fontWeight: FontWeight.w600,
        letterSpacing: 1.2,
      ),
    );
  }
}
