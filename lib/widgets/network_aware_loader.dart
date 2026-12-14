// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Loading indicator that grows a discreet "Retrying…" caption under
// the spinner whenever the network layer is inside a retry backoff.
//
// Drop in where a screen would otherwise show a bare
// `Center(child: AdaptiveProgressIndicator())` for a network-backed
// fetch. The caption only renders during the retry window, so a normal
// successful first attempt looks identical to a plain spinner.
//
// Listens to [NetworkRetryStatus.instance.activeRetries] directly via
// `ValueListenableBuilder` rather than going through a Riverpod
// provider — the state is a process-wide singleton with one writer
// (the Dio retry interceptor), so wrapping it in a provider would be
// dead weight. The widget rebuilds only when the count changes.

import 'package:material_ui/material_ui.dart';

import '../core/network/retry_status.dart';
import '../core/theme/spacing.dart';
import '../l10n/generated/app_localizations.dart';
import 'adaptive/adaptive.dart';

class NetworkAwareLoader extends StatelessWidget {
  const NetworkAwareLoader({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: ValueListenableBuilder<int>(
        valueListenable: NetworkRetryStatus.instance.activeRetries,
        builder: (context, count, _) {
          final retrying = count > 0;
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const AdaptiveProgressIndicator(),
              // Reserve no extra height when not retrying — the loader
              // should be visually identical to a bare spinner in the
              // common case.
              if (retrying) ...[
                const SizedBox(height: AppSpacing.md),
                Text(
                  AppLocalizations.of(context).networkRetrying,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}
