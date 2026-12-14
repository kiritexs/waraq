// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Icon catalogue — single source of truth for what icon each concept
// renders as. Keeping all icon access in one
// file means future style swaps land in one diff and widget tests can
// target `AppIcons.X` instead of a hard-coded `Icons.foo_outlined`.
//
// History note: this catalogue originally wrapped `phosphor_flutter`
// (Light 1.5 px strokes). That package subclasses `IconData`, which
// Flutter 3.44 forbids (IconData became a `final class`), and it's
// been unmaintained for 2+ years. We swapped to Material's built-in
// icon set — outlined variants for unselected / inline glyphs, filled
// variants for the selected nav state so `_FloatingNavTile` can still
// cross-fade between the two on selection.
//
// Everything returns `IconData`, so call sites (`AppIcons.X`) are
// unchanged from the Phosphor era.

import 'package:material_ui/material_ui.dart';

class AppIcons {
  AppIcons._();

  // ─── Bottom-nav / rail ──────────────────────────────────────────────
  // Outlined → filled on selection. `_FloatingNavTile` stacks the two
  // glyphs and cross-fades opacity off the same selection tween, so
  // the swap reads as one continuous morph.
  static IconData get libraryOutlined => Icons.bookmarks_outlined;
  static IconData get librarySelected => Icons.bookmarks;

  static IconData get updatesOutlined => Icons.notifications_outlined;
  static IconData get updatesSelected => Icons.notifications;

  // Material has no filled `history` variant — the active-pill
  // background does the contrast work, so the same glyph for both
  // states is fine (the cross-fade is a no-op here).
  static IconData get historyOutlined => Icons.history;
  static IconData get historySelected => Icons.history;

  static IconData get browseOutlined => Icons.explore_outlined;
  static IconData get browseSelected => Icons.explore;

  static IconData get moreOutlined => Icons.more_horiz;
  static IconData get moreSelected => Icons.more_horiz;

  // ─── More tab + Settings ───────────────────────────────────────────
  static IconData get settings => Icons.settings_outlined;
  static IconData get about => Icons.info_outline;
  static IconData get appearance => Icons.palette_outlined;
  static IconData get content => Icons.tune_outlined;

  static IconData get themeSystem => Icons.phone_android_outlined;
  static IconData get themeLight => Icons.light_mode_outlined;
  static IconData get themeDark => Icons.dark_mode_outlined;
  static IconData get themeAmoled => Icons.circle;

  static IconData get translate => Icons.translate;
  static IconData get language => Icons.language;

  static IconData get noNsfw => Icons.shield_outlined;

  // ─── Plugin / extension surfaces ───────────────────────────────────
  static IconData get extension => Icons.extension_outlined;
  static IconData get extensionOff => Icons.extension_off_outlined;
  static IconData get extensionUpdate => Icons.arrow_circle_up_outlined;

  // ─── About screen ──────────────────────────────────────────────────
  static IconData get book => Icons.menu_book_outlined;
  static IconData get license => Icons.copyright_outlined;
  static IconData get link => Icons.link;
  static IconData get copy => Icons.content_copy_outlined;
  static IconData get info => Icons.info_outline;
}
