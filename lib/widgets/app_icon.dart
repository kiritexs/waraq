// Phosphor icon catalogue — single source of truth for what icon each
// concept renders as. ARCHITECTURE.md §17.9. Keeping all Phosphor
// access in one file means future weight/style swaps land in one diff
// and widget tests can target `AppIcons.X` instead of a hard-coded
// `Icons.foo_outlined`.
//
// Weight convention (2026-05-18, revised again):
//   - `light` (1.5 px strokes) is the default for inline + unselected
//     glyphs. Gives a refined, hand-drawn feel that matches the rest
//     of the high-end chrome.
//   - Selected nav state uses `fill` — and `_FloatingNavTile`
//     cross-fades + scale-pops between the two on selection so the
//     change reads as a single fluid morph rather than a hard swap.
//   - Reserve `fill` elsewhere only when contrast against a coloured
//     background is critical (e.g. AMOLED tile icon).
//
// Reference: Linear / Vercel / Notion all use 1.5 px stroke icons
// (Lucide / Phosphor Light / Geist).

import 'package:flutter/widgets.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

// Local alias so every getter doesn't repeat the enum prefix.
const _light = PhosphorIconsStyle.light;
const _fill = PhosphorIconsStyle.fill;

class AppIcons {
  AppIcons._();

  // ─── Bottom-nav / rail ──────────────────────────────────────────────
  // Outlined → fill on selection. `_FloatingNavTile` stacks the two
  // glyphs and cross-fades opacity off the same selection tween, so
  // the swap reads as one continuous morph.
  static IconData get libraryOutlined => PhosphorIcons.bookmarkSimple(_light);
  static IconData get librarySelected => PhosphorIcons.bookmarkSimple(_fill);

  static IconData get updatesOutlined => PhosphorIcons.bell(_light);
  static IconData get updatesSelected => PhosphorIcons.bell(_fill);

  static IconData get historyOutlined =>
      PhosphorIcons.clockCounterClockwise(_light);
  static IconData get historySelected =>
      PhosphorIcons.clockCounterClockwise(_fill);

  static IconData get browseOutlined => PhosphorIcons.compass(_light);
  static IconData get browseSelected => PhosphorIcons.compass(_fill);

  static IconData get moreOutlined => PhosphorIcons.dotsThreeOutline(_light);
  static IconData get moreSelected => PhosphorIcons.dotsThreeOutline(_fill);

  // ─── More tab + Settings ───────────────────────────────────────────
  static IconData get settings => PhosphorIcons.gear(_light);
  static IconData get about => PhosphorIcons.info(_light);
  static IconData get appearance => PhosphorIcons.palette(_light);
  static IconData get content => PhosphorIcons.slidersHorizontal(_light);

  static IconData get themeSystem => PhosphorIcons.deviceMobile(_light);
  static IconData get themeLight => PhosphorIcons.sun(_light);
  static IconData get themeDark => PhosphorIcons.moon(_light);
  // AMOLED tile keeps `fill` — pure-black contrast benefits from a
  // solid glyph instead of a 1.5 px outline.
  static IconData get themeAmoled => PhosphorIcons.moonStars(_fill);

  static IconData get translate => PhosphorIcons.translate(_light);
  static IconData get language => PhosphorIcons.globe(_light);

  static IconData get noNsfw => PhosphorIcons.shieldCheckered(_light);

  // ─── Plugin / extension surfaces ───────────────────────────────────
  static IconData get extension => PhosphorIcons.puzzlePiece(_light);
  static IconData get extensionOff =>
      PhosphorIcons.puzzlePiece(PhosphorIconsStyle.thin);
  static IconData get extensionUpdate => PhosphorIcons.arrowCircleUp(_light);

  // ─── About screen ──────────────────────────────────────────────────
  static IconData get book => PhosphorIcons.bookOpen(_light);
  static IconData get license => PhosphorIcons.copyright(_light);
  static IconData get link => PhosphorIcons.link(_light);
  static IconData get copy => PhosphorIcons.copy(_light);
  static IconData get info => PhosphorIcons.info(_light);
}
