// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Inline full-screen state shown when a fetch failed because the source
// is behind a Cloudflare challenge. Distinct from the generic
// `ErrorState`: the primary action opens the solve flow, not a plain
// retry. On a successful solve it invokes [onSolved] (the screen's
// refresh) so the content loads without the user tapping again.
//
// Screens detect the case via `cloudflareUrlFromError(error)` and render
// this instead of `ErrorState` when the result is non-null.

import 'package:material_ui/material_ui.dart';

import '../../../core/theme/spacing.dart';
import '../../../l10n/generated/app_localizations.dart';
import 'cloudflare_solve.dart';

class CloudflareErrorState extends StatelessWidget {
  const CloudflareErrorState({
    super.key,
    required this.url,
    required this.onSolved,
  });

  /// The challenged URL — handed to the solve flow.
  final Uri url;

  /// Called after the user successfully applies a clearance. Typically
  /// the screen's refresh/retry so the content reloads immediately.
  final VoidCallback onSolved;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.shield_outlined,
              size: 64,
              color: scheme.onSurfaceVariant.withValues(alpha: 0.5),
            ),
            const SizedBox(height: AppSpacing.lg),
            Text(
              t.cloudflareTitle,
              style: Theme.of(context).textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              t.cloudflareErrorBody,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.lg),
            FilledButton.icon(
              icon: const Icon(Icons.shield_outlined),
              label: Text(t.cloudflareSolve),
              onPressed: () async {
                final solved = await solveCloudflare(context, url);
                if (solved == true) onSolved();
              },
            ),
          ],
        ),
      ),
    );
  }
}
