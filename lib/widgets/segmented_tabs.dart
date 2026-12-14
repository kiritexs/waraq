// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Segmented control for a small, fixed set of sibling views.
//
// Replaces Material's underline `TabBar` on Browse. Everything around it
// — the pill nav, `AppPanel`, the 16dp radii — is deliberately not stock
// Material, and the underline tab bar was the last piece of default
// chrome left on that screen, which is exactly the "this is a default
// Flutter app" tell the theme work set out to remove.
//
// Drives an existing `TabController`, so `TabBarView` keeps working
// unchanged: swiping between tabs still moves the indicator, because the
// controller is the single source of truth for both.
//
// Only for 2–4 destinations. Beyond that the segments get too narrow to
// label, and a scrollable tab bar is the honest control.

import 'package:material_ui/material_ui.dart';

import '../core/theme/spacing.dart';
import 'app_segmented_control.dart';

class SegmentedTabs extends StatefulWidget {
  const SegmentedTabs({
    super.key,
    required this.controller,
    required this.labels,
  }) : assert(
         labels.length >= 2 && labels.length <= 4,
         'Segmented control fits 2-4 labels; use a TabBar beyond that.',
       );

  final TabController controller;
  final List<String> labels;

  @override
  State<SegmentedTabs> createState() => _SegmentedTabsState();
}

class _SegmentedTabsState extends State<SegmentedTabs> {
  @override
  void initState() {
    super.initState();
    // `animation` (not the controller) so the thumb tracks a SWIPE
    // between tabs continuously, rather than jumping when the gesture
    // finishes. Listening to the controller alone makes drag-to-switch
    // feel disconnected from the indicator.
    widget.controller.animation?.addListener(_onTick);
  }

  @override
  void didUpdateWidget(SegmentedTabs old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      old.controller.animation?.removeListener(_onTick);
      widget.controller.animation?.addListener(_onTick);
    }
  }

  @override
  void dispose() {
    widget.controller.animation?.removeListener(_onTick);
    super.dispose();
  }

  void _onTick() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.sm,
        AppSpacing.lg,
        AppSpacing.sm,
      ),
      // Continuous position, so a half-completed swipe shows a
      // half-moved thumb.
      child: AppSegmentedControl(
        labels: widget.labels,
        position:
            widget.controller.animation?.value ??
            widget.controller.index.toDouble(),
        onSelected: widget.controller.animateTo,
      ),
    );
  }
}
