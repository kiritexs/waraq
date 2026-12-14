// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// The rows of the sheet kit (see app_sheet.dart): the header, an action,
// and a choice. Rows below the first are divided by an `outlineVariant`
// hairline, the way the board draws them.

import 'package:material_ui/material_ui.dart';

import '../../core/theme/spacing.dart';
import 'app_sheet_card.dart';

/// Centred title and message at the top of a card.
class AppSheetHeader extends StatelessWidget {
  const AppSheetHeader({super.key, this.title, this.message});

  final String? title;
  final String? message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.md,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (title != null)
            Semantics(
              header: true,
              child: Text(
                title!,
                textAlign: TextAlign.center,
                style: theme.textTheme.titleMedium,
              ),
            ),
          if (title != null && message != null)
            const SizedBox(height: AppSpacing.xs),
          if (message != null)
            Text(
              message!,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
        ],
      ),
    );
  }
}

/// One action in a card: centred label, optional leading icon, the error
/// colour when [destructive].
class AppSheetActionRow extends StatelessWidget {
  const AppSheetActionRow({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
    this.destructive = false,
    this.divided = true,
  });

  final String label;
  final VoidCallback onTap;
  final IconData? icon;
  final bool destructive;

  /// Draw the hairline above — off for the first row of a headerless card.
  final bool divided;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = destructive
        ? theme.colorScheme.error
        : theme.colorScheme.primary;
    return _Divided(
      divided: divided,
      child: Semantics(
        button: true,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: kAppSheetRowHeight),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.lg,
                vertical: AppSpacing.md,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: _iconSize(context, 20), color: color),
                    const SizedBox(width: AppSpacing.sm),
                  ],
                  Flexible(
                    child: Text(
                      label,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: color,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// One choice in a picker: a radio ([multi] false) or checkbox mark, an
/// optional [leading] (a cover, a source icon), the label and a subtitle.
class AppSheetOptionRow extends StatelessWidget {
  const AppSheetOptionRow({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.multi = false,
    this.subtitle,
    this.leading,
    this.divided = true,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final bool multi;
  final String? subtitle;
  final Widget? leading;
  final bool divided;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final mark = multi
        ? (selected ? Icons.check_box : Icons.check_box_outline_blank)
        : (selected
              ? Icons.radio_button_checked
              : Icons.radio_button_unchecked);
    return _Divided(
      divided: divided,
      child: MergeSemantics(
        child: Semantics(
          checked: selected,
          inMutuallyExclusiveGroup: !multi,
          child: InkWell(
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: kAppSheetRowHeight),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.lg,
                  vertical: AppSpacing.sm,
                ),
                child: Row(
                  children: [
                    Icon(
                      mark,
                      size: _iconSize(context, 24),
                      color: selected
                          ? scheme.primary
                          : scheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: AppSpacing.md),
                    if (leading != null) ...[
                      leading!,
                      const SizedBox(width: AppSpacing.md),
                    ],
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(label, style: theme.textTheme.bodyLarge),
                          if (subtitle != null)
                            Text(
                              subtitle!,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// An icon beside text grows with the text (capped), or at 2x text it
/// looks like a speck next to its own label.
double _iconSize(BuildContext context, double base) =>
    MediaQuery.textScalerOf(context).scale(base).clamp(base, base * 1.6);

class _Divided extends StatelessWidget {
  const _Divided({required this.divided, required this.child});

  final bool divided;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!divided) return child;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Divider(
          height: 1,
          thickness: 1,
          color: Theme.of(context).colorScheme.outlineVariant,
        ),
        child,
      ],
    );
  }
}
