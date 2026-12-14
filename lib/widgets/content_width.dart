// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// How wide content may grow on a big window (UI/UX batch 2, decision 1).
//
// Every page used to stretch: a settings row's label and its switch sat
// ~1000 px apart on desktop, a "Next" button was 1232 px wide. Lists and
// pages now stop at a reading width and centre; grids keep adding
// columns instead (they are not capped).
//
// Decided by the space the content actually has — the side rail already
// takes some — not by device type (Android window size classes).

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// The widths content may grow to.
abstract final class ContentWidths {
  /// Lists of rows: Library list, Updates, History, Browse, Downloads…
  static const double list = 840;

  /// A settings page: label and control stay within reach of each other.
  static const double settings = 640;

  /// A short form or a flow of steps (onboarding).
  static const double form = 520;
}

/// Two panes side by side — list beside detail — need an expanded-width
/// window (≥ 840) that is also tall enough (≥ 480): a phone on its side is
/// wide but short, and two panes there leave each a sliver.
bool isTwoPane(BuildContext context) {
  final size = MediaQuery.sizeOf(context);
  return size.width >= 840 && size.height >= 480;
}

/// Hands [builder] the side gutter that centres content of at most
/// [maxWidth] in the space this widget gets. For scroll views: put the
/// gutter INSIDE the scrollable (its padding, or a SliverPadding) so the
/// whole width still scrolls — a mouse wheel over the empty margins on
/// desktop keeps working, and the scrollbar stays at the window edge.
class ContentGutter extends StatelessWidget {
  const ContentGutter({
    super.key,
    this.maxWidth = ContentWidths.list,
    required this.builder,
  });

  final double maxWidth;
  final Widget Function(BuildContext context, double gutter) builder;

  /// The gutter for [available] width.
  static double of(double available, double maxWidth) =>
      math.max(0, (available - maxWidth) / 2);

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) =>
          builder(context, of(constraints.maxWidth, maxWidth)),
    );
  }
}

/// Centres a non-scrolling [child] at no more than [maxWidth].
class ContentWidth extends StatelessWidget {
  const ContentWidth({
    super.key,
    this.maxWidth = ContentWidths.list,
    required this.child,
  });

  final double maxWidth;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: child,
      ),
    );
  }
}
