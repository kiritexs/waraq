// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Fallback screen for unmatched routes and malformed deep links.
//
// GoRouter's `builder`s parse path params (e.g. an int novelId); a
// hand-typed or stale link like `/novel/abc` would otherwise throw a
// `FormatException` inside the builder and surface as a red error screen.
// We route those to this graceful page instead, and wire it as the
// router's top-level `errorBuilder` for genuinely-unmatched paths.

import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../l10n/generated/app_localizations.dart';

class RouteErrorScreen extends StatelessWidget {
  const RouteErrorScreen({super.key, this.message});

  /// Optional detail (e.g. the bad URL). Falls back to a generic line.
  final String? message;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.broken_image_outlined,
                size: 48,
                color: scheme.onSurfaceVariant,
              ),
              const SizedBox(height: 12),
              Text(
                t.routeNotFound,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              if (message != null) ...[
                const SizedBox(height: 6),
                Text(
                  message!,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => context.go('/library'),
                child: Text(t.routeNotFoundGoHome),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
