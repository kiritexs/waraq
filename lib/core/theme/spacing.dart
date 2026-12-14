// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Tailwind-style spacing scale.
//
// Use these constants instead of magic numbers in padding/margin/gap.
// Stick to the scale — if you need a value not on it, the design has
// drifted; reach for the next-closest value rather than inventing a
// new size.

abstract final class AppSpacing {
  /// 4 dp — fine spacing inside small components (icon-to-label).
  static const double xs = 4;

  /// 8 dp — small gaps, dense layouts.
  static const double sm = 8;

  /// 12 dp — between related elements in a card.
  static const double md = 12;

  /// 16 dp — default screen padding.
  static const double lg = 16;

  /// 24 dp — between sections.
  static const double xl = 24;

  /// 32 dp — major section breaks.
  static const double xxl = 32;

  /// 48 dp — hero spacing, empty states.
  static const double xxxl = 48;

  /// 64 dp — very loose, only for large empty regions.
  static const double huge = 64;
}
