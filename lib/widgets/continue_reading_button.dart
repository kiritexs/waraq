// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// The "Continue reading" / "Start reading" floating button — Library and
// Novel details.
//
// Solid accent with a soft accent-tinted shadow: it is the one primary
// action on those screens, and the indigo accent belongs on interactive
// surfaces. The pale tonal pill it replaces measured 1.05:1 against the
// paper background as a shape — it read as a label. (UI/UX batch 2,
// decision 7.)
//
// While a list scrolls down it folds to its icon, as Mihon's Resume
// button does, so it covers less of what the user is reading; scrolling
// up, or reaching the top, brings the words back. The screen wraps its
// body in [CollapseFabOnScroll] and hands the same notifier to the
// button.

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/rendering.dart' show ScrollDirection;
import 'package:material_ui/material_ui.dart';

import '../core/theme/theme_tokens.dart';

/// Hides a floating button's words while the user scrolls a list down,
/// and shows them again on the way up or at the top. Put it around the
/// scrolling body; give the same [extended] to the button.
class CollapseFabOnScroll extends StatelessWidget {
  const CollapseFabOnScroll({
    super.key,
    required this.extended,
    required this.child,
  });

  final ValueNotifier<bool> extended;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return NotificationListener<UserScrollNotification>(
      onNotification: (n) {
        // Vertical lists only: a horizontal strip (global search, tab
        // swipes) says nothing about reading down the page.
        if (n.metrics.axis != Axis.vertical) return false;
        switch (n.direction) {
          case ScrollDirection.reverse:
            extended.value = false;
          case ScrollDirection.forward:
            extended.value = true;
          case ScrollDirection.idle:
            if (n.metrics.pixels <= n.metrics.minScrollExtent) {
              extended.value = true;
            }
        }
        return false;
      },
      child: child,
    );
  }
}

class ContinueReadingButton extends StatelessWidget {
  const ContinueReadingButton({
    super.key,
    required this.label,
    required this.icon,
    required this.onPressed,
    this.extended,
  });

  final String label;
  final IconData icon;
  final VoidCallback onPressed;

  /// Whether the words show; null keeps them always.
  final ValueListenable<bool>? extended;

  static final ValueNotifier<bool> _always = ValueNotifier<bool>(true);

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final radius = BorderRadius.circular(AppRadius.card);
    return ValueListenableBuilder<bool>(
      valueListenable: extended ?? _always,
      builder: (context, showLabel, _) => Semantics(
        // The words are the name even while folded to the icon. The tap
        // is restated here: excluding the children's semantics drops the
        // InkWell's own action, and the button could not be pressed with
        // a screen reader.
        button: true,
        label: label,
        onTap: onPressed,
        excludeSemantics: true,
        child: Tooltip(
          message: showLabel ? '' : label,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: radius,
              // Soft and tinted, about a third of M3's default FAB
              // shadow: enough to float over a grid of covers without
              // the heavy grey halo that clashed with the flat chrome.
              boxShadow: [
                BoxShadow(
                  color: scheme.primary.withValues(alpha: 0.28),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Material(
              color: scheme.primary,
              shape: RoundedRectangleBorder(borderRadius: radius),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: onPressed,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    minHeight: 56,
                    minWidth: 56,
                  ),
                  child: Padding(
                    padding: EdgeInsetsDirectional.symmetric(
                      horizontal: showLabel ? 20 : 16,
                    ),
                    child: AnimatedSize(
                      duration: AppMotion.short,
                      curve: AppMotion.easeOut,
                      alignment: AlignmentDirectional.centerStart,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(icon, color: scheme.onPrimary),
                          if (showLabel) ...[
                            const SizedBox(width: 10),
                            Text(
                              label,
                              style: Theme.of(context).textTheme.labelLarge
                                  ?.copyWith(
                                    color: scheme.onPrimary,
                                    fontWeight: FontWeight.w600,
                                  ),
                            ),
                          ],
                        ],
                      ),
                    ),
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
