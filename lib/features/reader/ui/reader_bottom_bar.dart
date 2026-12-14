// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Reader bottom bar — floating action panel at the foot of every
// reader screen. Replaces the AppBar gear icon as the primary access
// point for settings / chapter list / prev-next nav.
//
// Layout (left → right):
//   prev chapter · chapters list · "N / M · 42%" counter · settings ·
//   next chapter
//
// Visually mirrors `FloatingBottomNav` — same pill shape, hair border,
// surfaceContainerHigh translucent fill with backdrop blur, low-blur
// shadow. Self-contained (no riverpod dependence) — the caller passes
// callbacks + current index/count.

import 'dart:ui';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart' show HapticFeedback;

import '../../../core/theme/theme_tokens.dart';
import '../../../l10n/generated/app_localizations.dart';

class ReaderBottomBar extends StatelessWidget {
  const ReaderBottomBar({
    super.key,
    required this.currentIndex,
    required this.total,
    required this.onPrev,
    required this.onNext,
    required this.onChaptersList,
    required this.onSettings,
    this.progressPercent,
    this.foregroundColor,
    this.surfaceColor,
    this.borderColor,
    this.compact = false,
  });

  /// 0-based position of the current chapter within the novel's full
  /// list (`siblings` from the ReaderState). Drives the "N / M" label
  /// + which of prev/next is enabled.
  final int currentIndex;

  /// Total chapter count for the novel.
  final int total;

  /// Null → prev button is disabled (we're on the first chapter).
  final VoidCallback? onPrev;

  /// Null → next button is disabled (we're on the last chapter).
  final VoidCallback? onNext;

  final VoidCallback onChaptersList;
  final VoidCallback onSettings;

  /// How far through the chapter the reader has scrolled, 0–100. Null
  /// hides the readout — either the user turned it off, or the chapter
  /// is shorter than the viewport so there is no meaningful progress to
  /// report. Appended to the chapter counter rather than given its own
  /// slot, so enabling it never changes the bar's layout.
  final int? progressPercent;

  /// Foreground/icon colour. Falls back to the active scheme's
  /// `onSurface`. Reader presets pass the preset's text colour so the
  /// bar blends with sepia / AMOLED bodies.
  final Color? foregroundColor;
  final Color? surfaceColor;
  final Color? borderColor;

  /// When true, the bar self-sizes to its content (no `Expanded`
  /// counter) and the N/M label sits inline between the chapters and
  /// settings buttons. Used by the desktop corner-anchored layout.
  /// When false (default), the chapter counter takes the central
  /// `Expanded` slot — mobile full-width layout.
  final bool compact;

  /// `3 / 120 · 42%` (Arabic `3 من 120 · 42%`), degrading to the counter
  /// and then to `—`. Localized, not a bare `'$n / $total'`: under an
  /// Arabic paragraph the neutral slash let the numbers swap, so chapter
  /// 5 of 30 read "30 / 5".
  String _label(AppLocalizations t) {
    if (total == 0) return '—';
    final counter = t.readerChapterCounter(currentIndex + 1, total);
    final p = progressPercent;
    return p == null ? counter : t.readerCounterWithProgress(counter, p);
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final fg = foregroundColor ?? scheme.onSurface;
    final surface = surfaceColor ?? scheme.surfaceContainerHigh;
    final border = borderColor ?? scheme.outlineVariant;
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.nav),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.55 : 0.08),
            blurRadius: 28,
            spreadRadius: -6,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadius.nav),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
          child: Container(
            decoration: BoxDecoration(
              color: surface.withValues(alpha: 0.88),
              borderRadius: BorderRadius.circular(AppRadius.nav),
              border: Border.all(color: border, width: 0.6),
            ),
            height: compact ? 52 : 60,
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
            child: Row(
              mainAxisSize: compact ? MainAxisSize.min : MainAxisSize.max,
              children: [
                _BarButton(
                  icon: Icons.skip_previous_outlined,
                  label: t.readerPreviousChapter,
                  onPressed: onPrev,
                  color: fg,
                ),
                _BarButton(
                  icon: Icons.list_outlined,
                  label: t.readerChaptersTitle,
                  onPressed: onChaptersList,
                  color: fg,
                ),
                if (compact)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Text(
                      _label(t),
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: fg.withValues(alpha: 0.75),
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  )
                else
                  Expanded(
                    child: Center(
                      child: Text(
                        _label(t),
                        style: Theme.of(context).textTheme.labelMedium
                            ?.copyWith(
                              color: fg.withValues(alpha: 0.75),
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                      ),
                    ),
                  ),
                _BarButton(
                  icon: Icons.tune_outlined,
                  label: t.readerSettingsTitle,
                  onPressed: onSettings,
                  color: fg,
                ),
                _BarButton(
                  icon: Icons.skip_next_outlined,
                  label: t.readerNextChapter,
                  onPressed: onNext,
                  color: fg,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BarButton extends StatelessWidget {
  const _BarButton({
    required this.icon,
    required this.label,
    required this.onPressed,
    required this.color,
  });

  final IconData icon;

  /// Required: these are the main reading controls, and an icon-only
  /// button without one is announced by a screen reader as just
  /// "button". As the tooltip it is also the semantics label.
  final String label;
  final VoidCallback? onPressed;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    return SizedBox(
      width: 44,
      height: 44,
      child: IconButton(
        iconSize: 22,
        tooltip: label,
        onPressed: enabled
            ? () {
                HapticFeedback.lightImpact();
                onPressed!();
              }
            : null,
        icon: Icon(
          icon,
          color: enabled ? color : color.withValues(alpha: 0.35),
        ),
      ),
    );
  }
}
