// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Reusable inline full-screen error state. Used when a fetch fails AND no
// cached data is on screen (the cache-aware degradation rule). When
// prior data IS visible, callers
// should fire a toast with Retry instead of rendering this widget.

import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:material_ui/material_ui.dart';

import '../l10n/generated/app_localizations.dart';

import '../core/theme/spacing.dart';

class ErrorState extends StatelessWidget {
  const ErrorState({
    super.key,
    required this.message,
    this.details,
    this.onRetry,
    this.retryLabel,
    this.icon = Icons.cloud_off_outlined,
  });

  final String message;

  /// The raw error, for developers — shown in DEBUG builds only. Users get
  /// [message], chosen by the error's type; the exception's own text
  /// ("Exception: Connection reset by peer") never reaches a release
  /// build's screen.
  final String? details;

  /// When non-null, a Retry button is shown.
  final VoidCallback? onRetry;

  /// Label for the retry button. Defaults to "Retry".
  final String? retryLabel;

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 64,
              color: scheme.onSurfaceVariant.withValues(alpha: 0.5),
            ),
            const SizedBox(height: AppSpacing.lg),
            Text(
              message,
              style: Theme.of(context).textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
            if (kDebugMode && details != null) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(
                details!,
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                textAlign: TextAlign.center,
                maxLines: 4,
                overflow: TextOverflow.ellipsis,
              ),
            ],
            if (onRetry != null) ...[
              const SizedBox(height: AppSpacing.lg),
              FilledButton.icon(
                icon: const Icon(Icons.refresh),
                label: Text(
                  retryLabel ?? AppLocalizations.of(context).commonRetry,
                ),
                onPressed: onRetry,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Empty state with the same layout as [ErrorState] but without the
/// red-flag energy. Used when a fetch succeeded but the result list is
/// empty (e.g., search with no matches).
///
/// With a [title] it is the two-line form a tab uses when it has nothing
/// yet ("No new chapters" over what to do about it): a larger icon, the
/// title, then [message] as the smaller line.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.message,
    this.icon = Icons.inbox_outlined,
    this.title,
    this.actionLabel,
    this.onAction,
  });

  final String message;
  final IconData icon;
  final String? title;

  /// Optional way out of the empty state (e.g. "Go to Library"). Both
  /// [actionLabel] and [onAction] must be set for the button to show.
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final title = this.title;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: title == null ? 56 : 64,
              color: scheme.onSurfaceVariant.withValues(alpha: 0.5),
            ),
            const SizedBox(height: AppSpacing.lg),
            if (title != null) ...[
              Text(title, style: text.titleMedium, textAlign: TextAlign.center),
              const SizedBox(height: AppSpacing.sm),
            ],
            Text(
              message,
              style: (title == null ? text.bodyMedium : text.bodySmall)
                  ?.copyWith(color: scheme.onSurfaceVariant),
              textAlign: TextAlign.center,
            ),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: AppSpacing.lg),
              FilledButton.tonal(
                onPressed: onAction,
                child: Text(actionLabel!),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
