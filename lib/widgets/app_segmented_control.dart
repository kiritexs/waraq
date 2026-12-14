// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// The segmented control's look: a sunken track, a raised accent thumb
// that slides between the segments, one word per segment.
//
// Shared by `SegmentedTabs` (Browse, driven by a TabController so a swipe
// moves the thumb) and the theme-mode picker (System / Light / Dark).
// Only for 2–4 choices: beyond that the segments get too narrow to label.

import 'package:material_ui/material_ui.dart';

class AppSegmentedControl extends StatelessWidget {
  const AppSegmentedControl({
    super.key,
    required this.labels,
    required this.position,
    required this.onSelected,
  }) : assert(
         labels.length >= 2 && labels.length <= 4,
         'Segmented control fits 2-4 labels; use a TabBar beyond that.',
       );

  final List<String> labels;

  /// Where the thumb is, 0 .. labels.length - 1; fractional mid-swipe.
  final double position;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final count = labels.length;
    final pos = position;
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: scheme.outlineVariant, width: 0.6),
      ),
      child: Stack(
        children: [
          // The thumb.
          //
          // `FractionallySizedBox`, NOT `Align(widthFactor:)`. Align
          // cannot size itself below the constraints it is given, and
          // `Positioned.fill` hands it TIGHT ones — so widthFactor was
          // silently ignored and the thumb painted across the entire
          // track. The whole control looked selected, and only the
          // label colours said otherwise. FractionallySizedBox applies
          // the fraction to the incoming constraint instead, which is
          // the one that survives being filled.
          //
          // `AlignmentDirectional` so it starts on the correct edge
          // under Arabic — a plain `Alignment` would run the indicator
          // backwards in RTL.
          Positioned.fill(
            child: FractionallySizedBox(
              alignment: AlignmentDirectional(
                // -1..1 across the track; with one segment there is no
                // travel, so guard the divide.
                count == 1 ? 0 : (pos / (count - 1)) * 2 - 1,
                0,
              ),
              widthFactor: 1 / count,
              child: Container(
                decoration: BoxDecoration(
                  // ACCENT, not a raised neutral surface.
                  //
                  // The obvious segmented-control thumb is a lighter
                  // surface on a sunken track (what iOS does, and what
                  // the design canvas drew). It does not survive this
                  // palette: `surface` and `surfaceContainerLow` are
                  // the SAME colour in dark (#0A0A0A) and in AMOLED
                  // (both black), so the selected segment had no
                  // visible container at all in two of the four
                  // themes — only the label's weight distinguished
                  // it. `primaryContainer` is the token the bottom nav
                  // already uses to say "this one is selected", it is
                  // defined distinctly in every theme, and reusing it
                  // means selection looks the same everywhere in the
                  // app.
                  color: scheme.primaryContainer,
                  borderRadius: BorderRadius.circular(9),
                  // Two layers, and a literal black rather than
                  // `scheme.shadow`: that token is black at 25% in
                  // dark, which is invisible against a near-black
                  // track. The thumb is the only raised thing on this
                  // control, so it has to actually read as raised.
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(
                        alpha: isDark ? 0.5 : 0.10,
                      ),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                    ),
                    BoxShadow(
                      color: Colors.black.withValues(
                        alpha: isDark ? 0.4 : 0.06,
                      ),
                      blurRadius: 2,
                      offset: const Offset(0, 1),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Row(
            children: [
              for (var i = 0; i < count; i++)
                Expanded(
                  child: _Segment(
                    label: labels[i],
                    // Fade between states with the same continuous
                    // value, so the text never snaps ahead of or
                    // behind the thumb.
                    selectedness: (1 - (pos - i).abs()).clamp(0.0, 1.0),
                    onTap: () => onSelected(i),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Segment extends StatelessWidget {
  const _Segment({
    required this.label,
    required this.selectedness,
    required this.onTap,
  });

  final String label;
  final double selectedness;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      selected: selectedness > 0.5,
      button: true,
      child: Material(
        color: Colors.transparent,
        // NO tint on the unselected segments. Lighting one up under the
        // cursor competes with the raised thumb for "which one is
        // active", and on a three-segment control there is only ever
        // one answer to that. The thumb itself is the feedback: it
        // starts travelling toward the tapped segment on the same
        // frame, which is faster and clearer than a highlight.
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(9),
          hoverColor: Colors.transparent,
          splashColor: Colors.transparent,
          highlightColor: Colors.transparent,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
            // Shrinks to fit rather than cutting a one-word label: at 2x
            // "Extensions" read "Extensi…", and a word has nowhere to wrap.
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                textAlign: TextAlign.center,
                maxLines: 1,
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: Color.lerp(
                    scheme.onSurfaceVariant,
                    scheme.onPrimaryContainer,
                    selectedness,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
