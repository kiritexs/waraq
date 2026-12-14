// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// The two surfaces of the sheet kit (see app_sheet.dart): a content card,
// and a card that is a single button.

import 'package:material_ui/material_ui.dart';

import '../../core/theme/spacing.dart';
import '../../core/theme/theme_tokens.dart';

const ShapeBorder _cardShape = RoundedRectangleBorder(
  borderRadius: BorderRadius.all(Radius.circular(AppRadius.bottomSheet)),
);

/// Minimum height of every tappable row and button card in a sheet.
const double kAppSheetRowHeight = 52;

/// A rounded `surfaceContainerHigh` card; ink and dividers stay inside it.
class AppSheetCard extends StatelessWidget {
  const AppSheetCard({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Theme.of(context).colorScheme.surfaceContainerHigh,
      shape: _cardShape,
      clipBehavior: Clip.antiAlias,
      child: child,
    );
  }
}

/// A whole card that is one button: Cancel below an action sheet, or the
/// filled confirm button below a picker or a form.
class AppSheetButtonCard extends StatelessWidget {
  const AppSheetButtonCard({
    super.key,
    required this.label,
    required this.onPressed,
    this.filled = false,
    this.busy = false,
  });

  final String label;

  /// Null shows the card disabled (a form whose input is not valid yet).
  final VoidCallback? onPressed;

  /// `primary` fill for a confirm; plain card for Cancel.
  final bool filled;

  /// Work in flight: a spinner in place of the label, and no second tap.
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final enabled = onPressed != null && !busy;
    // Busy keeps its colours: it is working, not unavailable.
    final active = enabled || busy;
    final background = !filled
        ? scheme.surfaceContainerHigh
        : active
        ? scheme.primary
        : scheme.onSurface.withValues(alpha: 0.12);
    final foreground = !filled
        ? scheme.onSurface
        : active
        ? scheme.onPrimary
        : scheme.onSurface.withValues(alpha: 0.38);
    return Semantics(
      button: true,
      enabled: enabled,
      label: busy ? label : null,
      child: Material(
        color: background,
        shape: _cardShape,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: enabled ? onPressed : null,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: kAppSheetRowHeight),
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.lg,
                  vertical: AppSpacing.md,
                ),
                child: busy
                    ? SizedBox.square(
                        dimension: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: foreground,
                        ),
                      )
                    : Text(
                        label,
                        textAlign: TextAlign.center,
                        style: Theme.of(
                          context,
                        ).textTheme.titleMedium?.copyWith(color: foreground),
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The body of a picker card: [header] stays put above [rows] that scroll
/// when there are many. Goes inside an [AppSheetCard].
class AppSheetList extends StatelessWidget {
  const AppSheetList({super.key, required this.header, required this.rows});

  final Widget header;
  final List<Widget> rows;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        header,
        Flexible(
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: rows,
            ),
          ),
        ),
      ],
    );
  }
}
