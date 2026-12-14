// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// How the bottom navigation is shaped and what it carries.
//
// WHY THESE THREE AND NOT A LIST OF DESIGNS
// -----------------------------------------
// A "pick your nav design" setting is usually a decision that did not
// get made, and it is paid for forever: every destination × every shape
// × every theme × RTL × text scaling has to keep working. So the axes
// here are deliberately the ones that are CHEAP and genuinely personal:
//
//   - `NavStyle` is only the CONTAINER. Both values render the exact
//     same tiles in the same equal-width slots; they differ in gutters,
//     corner radius and which way the shadow falls. Nothing about the
//     tile, the touch target, the label cap or the RTL behaviour changes
//     between them, which is what keeps two shapes from costing twice.
//   - `NavLabels` is density — the one that actually varies by person
//     and by screen, and the one LNReader exposes.
//   - Hiding Updates / History is LNReader's other setting. Someone who
//     reads one novel at a time needs neither, and at three destinations
//     the bar gets roomy for free.
//
// Deliberately absent: the old expanding-tile nav. It was the only
// variant that did not use equal slots, so it needed its own layout and
// its own reflow animation — and its reflow was the complaint that
// started this. Keeping it as a third style would mean keeping the
// problem.

/// The container the tiles sit in.
enum NavStyle {
  /// Full width, square against the screen edge, rounded only where it
  /// meets the content. Default: nothing should hover over a page of
  /// text, and this shape claims to be part of the page rather than an
  /// object floating above it. Also the widest — it does not spend
  /// 16dp a side on gutters, which is what five named tabs want.
  anchored('anchored'),

  /// A pill inset from all four edges, floating over the content.
  floating('floating');

  const NavStyle(this.key);
  final String key;

  static NavStyle fromKey(String? key) {
    for (final v in NavStyle.values) {
      if (v.key == key) return v;
    }
    return NavStyle.anchored;
  }
}

/// Which destinations show their name.
enum NavLabels {
  /// Every tab named. Default — choosing a destination should be
  /// reading, not glyph recognition.
  all('all'),

  /// Only the current tab is named, UNDER its icon. Saves a row of text
  /// at the cost of making the other four anonymous.
  selectedOnly('selected'),

  /// Only the current tab is named, BESIDE its icon — the active
  /// destination becomes a pill containing both, the rest collapse to
  /// glyphs.
  ///
  /// Placement is a value here rather than a second setting because the
  /// two are not independent: five tabs each showing an icon AND a label
  /// side by side need roughly 450 dp, and a phone is 360. "Beside" only
  /// fits because just one tab is named, so offering placement and
  /// visibility separately would create a combination that cannot
  /// render. One list, no invalid states.
  ///
  /// Alone among these, it lets the selected tile CHANGE WIDTH, which
  /// moves its neighbours. The fixed-width slots elsewhere exist so
  /// selection never shifts anything; here the expansion IS the effect.
  besideSelected('beside'),

  /// Icons only. Shortest bar; most room for the page.
  none('none');

  const NavLabels(this.key);
  final String key;

  /// Whether this mode names the selected destination at all.
  bool get showsSelectedLabel => this != NavLabels.none;

  /// Whether the label sits beside the icon rather than under it.
  bool get isBeside => this == NavLabels.besideSelected;

  /// Whether unselected destinations are named too.
  bool get namesEveryTab => this == NavLabels.all;

  static NavLabels fromKey(String? key) {
    for (final v in NavLabels.values) {
      if (v.key == key) return v;
    }
    return NavLabels.all;
  }
}
