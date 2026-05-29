// Responsive modal — bottom sheet on narrow viewports, side panel on
// wide ones. Same body widget in both cases; only the presentation
// container differs.
//
// Designed for sheets that have meaningful content (settings panels,
// chapter lists) — not for ephemeral pop-ups. Body should be a Column
// or ListView; the wrapper provides the height constraint + chrome.
//
// Breakpoint: 600 dp follows the rest of the app (matches
// AdaptiveShellScaffold's nav-bar ↔ nav-rail threshold).

import 'dart:ui';

import 'package:flutter/material.dart';

import '../core/theme/theme_tokens.dart';

const double _sidePanelBreakpoint = 600;
const double _sidePanelWidth = 400;
// Max height of the bottom-sheet body as a fraction of screen height.
// The body is content-sized (a Column / fixed-height TabBarView), so this
// is an upper bound, not a forced height.
const double _bottomSheetHeightFactor = 0.45;

/// Shows a modal sheet whose presentation adapts to viewport width.
///
/// - **< 600 dp:** `showModalBottomSheet` with a drag handle, body
///   sized to ~75 % screen height.
/// - **≥ 600 dp:** custom side-panel route — slides in from the
///   trailing edge (right in LTR, left in RTL), ~400 dp wide,
///   anchored with safe-area padding. Tap outside or back to dismiss.
///
/// The `body` builder receives a context inside whichever container
/// won. It should produce a Column / ListView that fills the
/// container's available height (we constrain it for you).
Future<T?> showResponsiveSheet<T>(
  BuildContext context, {
  required WidgetBuilder body,
  String? title,
}) async {
  final width = MediaQuery.sizeOf(context).width;
  if (width < _sidePanelBreakpoint) {
    return showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) {
        final h = MediaQuery.sizeOf(ctx).height * _bottomSheetHeightFactor;
        return SafeArea(
          child: Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.viewInsetsOf(ctx).bottom,
            ),
            child: SizedBox(height: h - (h * .4), child: body(ctx)),
          ),
        );
      },
    );
  }
  return _showSidePanel<T>(context, body: body, title: title);
}

Future<T?> _showSidePanel<T>(
  BuildContext context, {
  required WidgetBuilder body,
  String? title,
}) async {
  return Navigator.of(
    context,
  ).push<T>(_SidePanelRoute<T>(body: body, title: title));
}

class _SidePanelRoute<T> extends PopupRoute<T> {
  _SidePanelRoute({required this.body, this.title});

  final WidgetBuilder body;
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

class _SidePanel extends StatelessWidget {
  const _SidePanel({required this.body, this.title});

  final WidgetBuilder body;
  final String? title;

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
                      if (title != null)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 18, 8, 8),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  title!,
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
                      Expanded(child: body(context)),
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
