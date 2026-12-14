// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Reveal painted behind a `Dismissible` row during a swipe — an icon +
// label aligned to the swiped edge over a tinted background. Direction-
// aware via `AlignmentDirectional` so it mirrors under RTL. Shared by the
// Novel-Details chapter rows (swipe to mark-read / bookmark) and the
// History feed (swipe to remove an entry).

import 'package:material_ui/material_ui.dart';

import '../core/theme/spacing.dart';

class SwipeReveal extends StatelessWidget {
  const SwipeReveal({
    super.key,
    required this.alignment,
    required this.color,
    required this.onColor,
    required this.icon,
    required this.label,
    required this.iconLeading,
  });

  final AlignmentGeometry alignment;
  final Color color;
  final Color onColor;
  final IconData icon;
  final String label;

  /// When true the icon sits before the label (leading edge); when false
  /// the label comes first — so the icon always hugs the swiped edge.
  final bool iconLeading;

  @override
  Widget build(BuildContext context) {
    final iconWidget = Icon(icon, color: onColor);
    final labelWidget = Text(
      label,
      style: Theme.of(context).textTheme.labelLarge?.copyWith(color: onColor),
    );
    return Container(
      color: color,
      alignment: alignment,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: iconLeading
            ? [iconWidget, const SizedBox(width: AppSpacing.sm), labelWidget]
            : [labelWidget, const SizedBox(width: AppSpacing.sm), iconWidget],
      ),
    );
  }
}
