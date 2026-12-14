// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Floating sheet kit — the app's one way to ask, confirm and pick
// (direction C).
//
// A sheet is one or more cards floating above the bottom edge, never a
// dialog in the middle of the screen: the question and its actions in one
// card, Cancel (or the confirm button) in its own card below, where the
// thumb already is. The same frame carries pickers and short text input.
//
//   showAppSheet          the route: scrim, root navigator, keyboard
//   AppSheetFrame         the layout: margins, insets, max width, gaps
//   AppSheetCard          a rounded surface card
//   AppSheetButtonCard    a whole card that is one button (Cancel / confirm)
//   AppSheetHeader        centred title + message
//   AppSheetActionRow     one action (destructive in the error colour)
//   AppSheetOptionRow     one choice (radio or checkbox)
//
// `showAppActionSheet`, `confirmPermanentAction` and the pickers in
// app_action_sheet.dart are built from these.

import 'package:material_ui/material_ui.dart';

import '../../core/theme/spacing.dart';

/// Widest a sheet gets: on a tablet or desktop the cards stay a readable
/// column at the bottom centre instead of stretching edge to edge.
const double kAppSheetMaxWidth = 440;

/// Shows [builder]'s [AppSheetFrame] as a modal sheet.
///
/// On the ROOT navigator, so the scrim and the cards cover the shell's
/// floating bottom nav (a branch navigator would draw them under it).
/// Dismissing (scrim tap, back, swipe down) completes with null — callers
/// treat null as "no".
///
/// [enableDrag] false keeps a swipe from closing it: a swipe closes the
/// sheet directly, past any `PopScope` the sheet sets while it works.
Future<T?> showAppSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool enableDrag = true,
}) {
  final size = MediaQuery.sizeOf(context);
  return showModalBottomSheet<T>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    elevation: 0,
    showDragHandle: false,
    enableDrag: enableDrag,
    constraints: BoxConstraints(
      maxWidth: kAppSheetMaxWidth + AppSpacing.md * 2,
      // Room for the status bar: a long list scrolls inside its card.
      maxHeight: size.height * 0.92,
    ),
    builder: builder,
  );
}

/// Lays out a sheet's cards: [AppSpacing.md] from the sides and above the
/// bottom inset, [AppSpacing.sm] between cards, lifted by the keyboard.
///
/// Every child but the last may shrink: give a long card a scrollable body
/// and the frame keeps the last card (Cancel / confirm) on screen.
class AppSheetFrame extends StatelessWidget {
  const AppSheetFrame({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < children.length; i++) ...[
              if (i > 0) const SizedBox(height: AppSpacing.sm),
              if (i < children.length - 1)
                Flexible(child: children[i])
              else
                children[i],
            ],
          ],
        ),
      ),
    );
  }
}
