// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// The selection-mode bars — one pair for every list that selects:
// Library (novels), History (entries), Novel details and Updates
// (chapters). UI/UX batch 2, decision 2.
//
// Top: exit, the count, and "Select all" in words (Invert, where a list
// offers it, in the overflow). Bottom: a floating card at thumb height
// with every action as an icon over its words — unlabelled icons ("which
// one is mark previous as read?") were the problem. At most four show;
// more go under "More", in the app's action sheet.

import 'package:material_ui/material_ui.dart';

import '../core/theme/spacing.dart';
import '../core/theme/theme_tokens.dart';
import '../l10n/generated/app_localizations.dart';
import 'app_sheet/app_sheets.dart';

/// One action of an [AppSelectionBar].
class AppSelectionAction {
  const AppSelectionAction({
    required this.icon,
    required this.label,
    required this.onPressed,
    this.destructive = false,
  });

  final IconData icon;
  final String label;

  /// Null shows the action disabled (it stays in place, so the bar does
  /// not shift as the selection changes).
  final VoidCallback? onPressed;

  /// Drawn in the error colour: it removes something.
  final bool destructive;
}

/// Selection-mode top bar: exit, count, Select all (or Select none when
/// everything is picked), and Invert in the overflow when offered.
class AppSelectionTopBar extends StatelessWidget
    implements PreferredSizeWidget {
  const AppSelectionTopBar({
    super.key,
    required this.count,
    required this.onExit,
    required this.onSelectAll,
    this.allSelected = false,
    this.onInvert,
  });

  final int count;
  final VoidCallback onExit;
  final VoidCallback onSelectAll;

  /// Everything is picked: the button reads "Select none" and exits.
  final bool allSelected;
  final VoidCallback? onInvert;

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return AppBar(
      leading: IconButton(
        icon: const Icon(Icons.close),
        tooltip: t.selectionExit,
        onPressed: onExit,
      ),
      title: Text(t.selectionCount(count)),
      actions: [
        TextButton(
          onPressed: allSelected ? onExit : onSelectAll,
          child: Text(
            allSelected ? t.selectionSelectNone : t.selectionSelectAll,
          ),
        ),
        if (onInvert != null)
          PopupMenuButton<int>(
            icon: const Icon(Icons.more_vert),
            tooltip: t.selectionMore,
            onSelected: (_) => onInvert!(),
            itemBuilder: (_) => [
              PopupMenuItem(value: 0, child: Text(t.selectionInvert)),
            ],
          ),
        const SizedBox(width: AppSpacing.xs),
      ],
    );
  }
}

/// Selection-mode actions: a floating card, each action an icon over its
/// words. Put it in `Scaffold.bottomNavigationBar`.
class AppSelectionBar extends StatelessWidget {
  const AppSelectionBar({super.key, required this.actions});

  final List<AppSelectionAction> actions;

  /// More than this and the last slot becomes "More".
  static const int maxVisible = 4;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final overflow = actions.length > maxVisible;
    final visible = overflow ? actions.take(maxVisible - 1).toList() : actions;
    // Disabled actions stay out of the sheet: a sheet row has no disabled
    // state, and picking one would close the sheet and do nothing.
    final rest = overflow
        ? actions
              .skip(maxVisible - 1)
              .where((a) => a.onPressed != null)
              .toList()
        : const <AppSelectionAction>[];

    Future<void> openMore() async {
      final picked = await showAppActionSheet<int>(
        context: context,
        actions: [
          for (var i = 0; i < rest.length; i++)
            AppSheetAction(
              value: i,
              label: rest[i].label,
              icon: rest[i].icon,
              destructive: rest[i].destructive,
            ),
        ],
      );
      if (picked != null) rest[picked].onPressed?.call();
    }

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.xs,
          AppSpacing.md,
          AppSpacing.md,
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: scheme.surfaceContainerHigh,
            borderRadius: BorderRadius.circular(AppRadius.bottomSheet),
            border: Border.all(color: scheme.outlineVariant, width: 0.6),
            boxShadow: [
              BoxShadow(
                color: scheme.shadow.withValues(
                  alpha: Theme.of(context).brightness == Brightness.dark
                      ? 0.4
                      : 0.10,
                ),
                blurRadius: 24,
                spreadRadius: -8,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.xs),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final a in visible) Expanded(child: _ActionTile(a)),
                if (overflow)
                  Expanded(
                    child: _ActionTile(
                      AppSelectionAction(
                        icon: Icons.more_horiz,
                        label: t.selectionMore,
                        onPressed: rest.isEmpty ? null : openMore,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ActionTile extends StatelessWidget {
  const _ActionTile(this.action);

  final AppSelectionAction action;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final enabled = action.onPressed != null;
    final base = action.destructive ? scheme.error : scheme.onSurface;
    final color = enabled ? base : scheme.onSurface.withValues(alpha: 0.38);
    return Semantics(
      button: true,
      enabled: enabled,
      label: action.label,
      // Restated: excluding the children's semantics drops the InkWell's
      // tap, and a screen reader could not press the action.
      onTap: action.onPressed,
      excludeSemantics: true,
      child: InkWell(
        onTap: action.onPressed,
        borderRadius: BorderRadius.circular(AppRadius.card),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              vertical: AppSpacing.sm,
              horizontal: AppSpacing.xs,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(action.icon, size: 22, color: color),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  action.label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: color,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
