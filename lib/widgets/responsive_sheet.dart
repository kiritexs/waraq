// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Responsive modal — an expandable bottom sheet on narrow viewports, a
// side panel on wide ones. Same body builder in both cases; only the
// presentation container differs.
//
// The bottom sheet OPENS at 40 % of the screen and can be STRETCHED up to
// 95 % (Material `DraggableScrollableSheet`): drag the grab handle, or drag
// the body's own scroll view when it's at the top. Body builders receive
// the container's `ScrollController` — a body's primary scroll view should
// use it so content-drag also resizes the sheet.
//
// Breakpoint: 600 dp follows the rest of the app (matches
// AdaptiveShellScaffold's nav-bar ↔ nav-rail threshold).

import 'dart:ui';

import 'package:material_ui/material_ui.dart';

import '../core/theme/theme_tokens.dart';

const double _sidePanelBreakpoint = 600;
const double _sidePanelWidth = 400;

// Bottom-sheet stretch range, as fractions of screen height.
const double _initialSheetSize = 0.4;
const double _minSheetSize = 0.25;
const double _maxSheetSize = 0.95;

/// Body builder for [showResponsiveSheet]. Receives the container's
/// [ScrollController]; a body's primary scroll view should use it so that
/// dragging the content also stretches the sheet (on mobile).
typedef ResponsiveSheetBody =
    Widget Function(BuildContext context, ScrollController scrollController);

/// Shows a modal sheet whose presentation adapts to viewport width.
///
/// - **< 600 dp:** a `DraggableScrollableSheet` that opens at 40 % of the
///   screen and stretches up to 95 % — drag the grab handle or the body's
///   scroll view.
/// - **≥ 600 dp:** custom side-panel route — slides in from the trailing
///   edge (right in LTR, left in RTL), ~400 dp wide.
Future<T?> showResponsiveSheet<T>(
  BuildContext context, {
  required ResponsiveSheetBody body,
  String? title,
}) async {
  final width = MediaQuery.sizeOf(context).width;
  if (width < _sidePanelBreakpoint) {
    return showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      // Present on the ROOT navigator so the sheet + its scrim layer ABOVE
      // the shell's floating bottom nav. Without this the sheet mounts in
      // the branch navigator (inside the shell body) and the nav, drawn in
      // the shell's Stack above that body, floats over the sheet's bottom.
      useRootNavigator: true,
      // Transparent — the DraggableScrollableSheet draws its own surface +
      // rounded top so it resizes cleanly as it stretches.
      backgroundColor: Colors.transparent,
      builder: (ctx) => _ExpandableSheet(body: body),
    );
  }
  return _showSidePanel<T>(context, body: body, title: title);
}

/// Bottom sheet that opens at [_initialSheetSize] and stretches to
/// [_maxSheetSize]. Draggable via the grab handle or the body's scroll view.
class _ExpandableSheet extends StatefulWidget {
  const _ExpandableSheet({required this.body});

  final ResponsiveSheetBody body;

  @override
  State<_ExpandableSheet> createState() => _ExpandableSheetState();
}

class _ExpandableSheetState extends State<_ExpandableSheet> {
  final _sheetController = DraggableScrollableController();

  @override
  void dispose() {
    _sheetController.dispose();
    super.dispose();
  }

  // Drag on the grab handle → resize the sheet directly, so it stretches
  // even when the body's own scroll view isn't the thing being touched
  // (e.g. the tabbed chapter-options sheet). Dragging up grows it.
  void _onHandleDrag(DragUpdateDetails d) {
    if (!_sheetController.isAttached) return;
    final h = MediaQuery.sizeOf(context).height;
    if (h <= 0) return;
    final next = (_sheetController.size - d.primaryDelta! / h).clamp(
      _minSheetSize,
      _maxSheetSize,
    );
    _sheetController.jumpTo(next);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final sheetBg =
        Theme.of(context).bottomSheetTheme.backgroundColor ?? scheme.surface;
    return DraggableScrollableSheet(
      controller: _sheetController,
      expand: false,
      initialChildSize: _initialSheetSize,
      minChildSize: _minSheetSize,
      maxChildSize: _maxSheetSize,
      builder: (ctx, scrollController) {
        return Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: sheetBg,
              borderRadius: BorderRadius.vertical(
                top: Radius.circular(AppRadius.bottomSheet),
              ),
            ),
            child: Column(
              children: [
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onVerticalDragUpdate: _onHandleDrag,
                  child: const _SheetGrabHandle(),
                ),
                Expanded(child: widget.body(ctx, scrollController)),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _SheetGrabHandle extends StatelessWidget {
  const _SheetGrabHandle();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Container(
        width: 36,
        height: 4,
        decoration: BoxDecoration(
          color: scheme.onSurfaceVariant.withValues(alpha: 0.4),
          borderRadius: BorderRadius.circular(2),
        ),
      ),
    );
  }
}

Future<T?> _showSidePanel<T>(
  BuildContext context, {
  required ResponsiveSheetBody body,
  String? title,
}) async {
  // Root navigator so the panel + scrim sit above the whole shell (matches
  // the bottom-sheet branch on narrow widths).
  return Navigator.of(
    context,
    rootNavigator: true,
  ).push<T>(_SidePanelRoute<T>(body: body, title: title));
}

class _SidePanelRoute<T> extends PopupRoute<T> {
  _SidePanelRoute({required this.body, this.title});

  final ResponsiveSheetBody body;
  final String? title;

  @override
  Color? get barrierColor => Colors.black.withValues(alpha: 0.32);

  @override
  bool get barrierDismissible => true;

  @override
  String? get barrierLabel => 'Dismiss';

  @override
  Duration get transitionDuration => const Duration(milliseconds: 280);

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    return _SidePanel(body: body, title: title);
  }

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    // Slide in from the trailing edge — flips automatically under
    // RTL because we use AlignmentDirectional in the offset tween.
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final beginX = isRtl ? -1.0 : 1.0;
    return SlideTransition(
      position: Tween<Offset>(
        begin: Offset(beginX, 0),
        end: Offset.zero,
      ).animate(CurvedAnimation(parent: animation, curve: Curves.easeOutCubic)),
      child: child,
    );
  }
}

class _SidePanel extends StatefulWidget {
  const _SidePanel({required this.body, this.title});

  final ResponsiveSheetBody body;
  final String? title;

  @override
  State<_SidePanel> createState() => _SidePanelState();
}

class _SidePanelState extends State<_SidePanel> {
  final _controller = ScrollController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Align(
      alignment: AlignmentDirectional.centerEnd,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.bottomSheet),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
              child: Container(
                width: _sidePanelWidth,
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHigh.withValues(alpha: 0.96),
                  borderRadius: BorderRadius.circular(AppRadius.bottomSheet),
                  border: Border.all(color: scheme.outlineVariant, width: 0.6),
                ),
                child: Material(
                  type: MaterialType.transparency,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (widget.title != null)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 18, 8, 8),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  widget.title!,
                                  style: Theme.of(context).textTheme.titleLarge,
                                ),
                              ),
                              IconButton(
                                icon: const Icon(Icons.close),
                                onPressed: () => Navigator.of(context).pop(),
                                tooltip: 'Close',
                              ),
                            ],
                          ),
                        ),
                      Expanded(child: widget.body(context, _controller)),
                    ],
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
