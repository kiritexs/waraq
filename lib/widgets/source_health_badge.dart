// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// "Not responding" — the label a source wears after it has failed for
// every one of the user's novels on it.
//
// Kept as a shared widget because the same verdict has to read
// identically in Browse › Sources and Browse › Migrate: two badges that
// mean the same thing but don't look the same get read as two different
// problems.
//
// Deliberately NOT an error colour. The source being down is not the
// user's mistake and there is nothing to fix — a red badge on a list
// people scroll past every day is alarm fatigue. Warning-toned, quiet,
// and it disappears by itself the moment the source answers again.

import 'package:material_ui/material_ui.dart';

import '../core/theme/spacing.dart';
import '../l10n/generated/app_localizations.dart';

class SourceHealthBadge extends StatelessWidget {
  const SourceHealthBadge({super.key});

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    // Tertiary is the palette's non-alarming "attention" slot; error is
    // reserved for things the user can act on.
    final fg = scheme.tertiary;

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: 1,
      ),
      decoration: BoxDecoration(
        color: fg.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.cloud_off_outlined, size: 12, color: fg),
          const SizedBox(width: 4),
          Text(
            t.sourceNotResponding,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: fg,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
