// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// An icon button with its progress drawn as a ring around it — the pause
// / resume control of a download, where the progress sits on the thing
// you would tap to stop it (Mihon's chapter download button does the
// same). The ring is decoration for sight: screen readers get the
// progress from the row's words, so it is excluded here.

import 'package:material_ui/material_ui.dart';

class ProgressRingButton extends StatelessWidget {
  const ProgressRingButton({
    super.key,
    required this.value,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.paused = false,
  });

  /// 0–1. Null spins: work is running but nothing has finished yet, so a
  /// determinate ring would sit at zero and look stuck.
  final double? value;
  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  /// Drawn in the neutral colour: the arc is frozen.
  final bool paused;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      width: 48,
      height: 48,
      child: Stack(
        alignment: Alignment.center,
        children: [
          ExcludeSemantics(
            // The approved board's size (6C): a 30 dp ring around a
            // 16 dp glyph, inside a 48 dp touch target.
            child: SizedBox(
              width: 30,
              height: 30,
              child: CircularProgressIndicator(
                value: value,
                strokeWidth: 3,
                strokeCap: StrokeCap.round,
                backgroundColor: scheme.onSurfaceVariant.withValues(
                  alpha: 0.18,
                ),
                color: paused ? scheme.onSurfaceVariant : scheme.primary,
              ),
            ),
          ),
          IconButton(
            icon: Icon(icon, size: 16),
            color: scheme.onSurface,
            tooltip: tooltip,
            onPressed: onPressed,
          ),
        ],
      ),
    );
  }
}
