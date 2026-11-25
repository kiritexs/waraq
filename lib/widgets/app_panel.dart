// Hand-crafted panel + row + section header — replaces the M3 Card +
// ListTile look across settings-style screens.
//
// Why custom rather than re-skinning Material:
//   - Default `Card` always feels Material-y (corner radius, elevation,
//     ink ripple shape, internal margin behaviour). Even with theme
//     overrides the ripples + indent give it away.
//   - Default `ListTile` has a fixed 56dp height + Material ripple
//     that fights against editorial designs.
//
// Linear / Vercel / Stripe-style panels are just rounded containers
// with a hair border and rows separated by 0.5px hairlines. That's
// what these widgets produce.

import 'package:material_ui/material_ui.dart';

import '../core/theme/spacing.dart';
import '../core/theme/theme_tokens.dart';

/// A grouped panel of [children] — typically a stack of [AppListRow]s.
/// Renders with a hair border, sharp 12dp corners, and divider
/// hairlines auto-inserted between children unless `separator` is set
/// to `null`.
class AppPanel extends StatelessWidget {
  const AppPanel({
    super.key,
    required this.children,
    this.padding = EdgeInsets.zero,
    this.separator,
  });

  final List<Widget> children;
  final EdgeInsetsGeometry padding;

  /// Override to disable or customise the divider between rows.
  /// Default: a 0.5dp `outlineVariant` line.
  final Widget? separator;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final sep =
        separator ??
        Divider(height: 0.5, thickness: 0.5, color: scheme.outlineVariant);
    return Container(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: scheme.outlineVariant, width: 0.6),
      ),
      child: Padding(
        padding: padding,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < children.length; i++) ...[
              if (i > 0) sep,
              children[i],
            ],
          ],
        ),
      ),
    );
  }
}

/// A row inside an [AppPanel]. Different from `ListTile` in that:
///   - taller (60dp default vs M3's 56dp);
///   - icon is NOT inside a tinted background, just a flat 18dp glyph
///     in `onSurfaceVariant`;
///   - chevron uses `onSurfaceVariant` (subtle) instead of inheriting
///     the icon theme's foreground;
///   - tap surface stretches edge-to-edge — no internal margin.
class AppListRow extends StatelessWidget {
  const AppListRow({
    super.key,
    required this.title,
    this.subtitle,
    this.leadingIcon,
    this.leading,
    this.trailing,
    this.onTap,
    this.destructive = false,
  }) : assert(
         leadingIcon == null || leading == null,
         'Pass either leadingIcon or leading, not both.',
       );

  final String title;
  final String? subtitle;
  final IconData? leadingIcon;

  /// Escape hatch for rows that need a richer leading visual than a
  /// flat icon — e.g. reader-preset swatches.  Wins over [leadingIcon]
  /// when set (assert prevents both from being passed).
  final Widget? leading;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final titleColor = destructive ? scheme.error : scheme.onSurface;
    final iconColor = destructive ? scheme.error : scheme.onSurfaceVariant;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: 14,
        ),
        child: Row(
          children: [
            if (leading != null) ...[
              leading!,
              const SizedBox(width: 14),
            ] else if (leadingIcon != null) ...[
              Icon(leadingIcon, size: 18, color: iconColor),
              const SizedBox(width: 14),
            ],
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: text.bodyLarge?.copyWith(
                      color: titleColor,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle!,
                      style: text.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (trailing != null) ...[const SizedBox(width: 12), trailing!],
          ],
        ),
      ),
    );
  }
}

/// A small all-caps wide-tracked label above an [AppPanel].
/// Matches the convention Notion / Linear use in settings panes —
/// signals "this is a section heading" without using a heavy bar.
class AppSectionHeader extends StatelessWidget {
  const AppSectionHeader(this.label, {super.key});

  final String label;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.xl,
        AppSpacing.lg,
        AppSpacing.sm,
      ),
      child: Text(
        label.toUpperCase(),
        style: text.labelSmall?.copyWith(
          color: scheme.onSurfaceVariant,
          fontWeight: FontWeight.w600,
          letterSpacing: 1.2,
        ),
      ),
    );
  }
}
