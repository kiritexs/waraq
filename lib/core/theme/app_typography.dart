// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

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

import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';

import '../platform/platform_style.dart';

class AppTypography {
  AppTypography._();

  /// Builds the text theme for [platform].
  ///
  /// On **iOS** this returns the SYSTEM font (SF Pro, and SF Arabic for
  /// Arabic) at Apple's 17pt body scale with neutral tracking. That single
  /// swap carries most of the "this is a native iOS app" feeling: Inter is
  /// the loudest non-native tell on iPhone, and the system font is also
  /// strictly better for the Arabic-first goal — SF Arabic ships with the
  /// OS, whereas Inter has no Arabic coverage and silently falls back to an
  /// unspecified face mid-string.
  ///
  /// Everywhere else it keeps the hand-tuned Inter scale with the tight
  /// tracking that gives the app its Linear/Vercel character.
  static TextTheme build(ColorScheme scheme, {TargetPlatform? platform}) {
    final ios = isIOSPlatform(platform ?? stylePlatform);
    // `null` fontFamily on the Cupertino typography resolves to the OS
    // system face; we only borrow the family + metrics here, since every
    // colour below is overridden from `scheme`.
    final base = ios ? Typography.blackCupertino : GoogleFonts.interTextTheme();
    // Apple's type scale is optically looser than Inter's: negative
    // tracking on SF reads as cramped, so iOS zeroes it out.
    double tr(double v) => ios ? 0 : v;
    return TextTheme(
      // Display / headlines — heavy weight, tight tracking, large.
      displayLarge: base.displayLarge?.copyWith(
        color: scheme.onSurface,
        fontWeight: FontWeight.w700,
        letterSpacing: tr(-1.2),
      ),
      displayMedium: base.displayMedium?.copyWith(
        color: scheme.onSurface,
        fontWeight: FontWeight.w700,
        letterSpacing: tr(-1.0),
      ),
      displaySmall: base.displaySmall?.copyWith(
        color: scheme.onSurface,
        fontWeight: FontWeight.w700,
        letterSpacing: tr(-0.8),
      ),
      headlineLarge: base.headlineLarge?.copyWith(
        color: scheme.onSurface,
        fontWeight: FontWeight.w700,
        letterSpacing: tr(-0.6),
      ),
      headlineMedium: base.headlineMedium?.copyWith(
        color: scheme.onSurface,
        fontWeight: FontWeight.w700,
        letterSpacing: tr(-0.4),
      ),
      headlineSmall: base.headlineSmall?.copyWith(
        color: scheme.onSurface,
        fontWeight: FontWeight.w600,
        letterSpacing: tr(-0.3),
      ),

      // Titles — medium-bold for AppBars + section headings.
      titleLarge: base.titleLarge?.copyWith(
        color: scheme.onSurface,
        fontWeight: FontWeight.w700,
        letterSpacing: tr(-0.3),
        fontSize: 20,
      ),
      titleMedium: base.titleMedium?.copyWith(
        color: scheme.onSurface,
        fontWeight: FontWeight.w600,
        letterSpacing: tr(-0.15),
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
        fontSize: ios ? 17 : null,
      ),
      bodyMedium: base.bodyMedium?.copyWith(
        color: scheme.onSurface,
        fontWeight: FontWeight.w400,
        height: 1.5,
        fontSize: ios ? 17 : null,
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
