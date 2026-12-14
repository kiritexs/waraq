// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// A short explanatory note under a panel: an info icon beside secondary
// text, set slightly in from the panel's edge.
//
// Used where a screen has to say something the user should know but not
// act on — where downloads live, what a backup cannot carry, who stands
// behind installed sources. One widget so the three read as the same kind
// of thing; they were hand-copied twice before About needed a third.

import 'package:material_ui/material_ui.dart';

import '../core/theme/spacing.dart';

class AppInfoNote extends StatelessWidget {
  const AppInfoNote(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline, size: 18, color: scheme.onSurfaceVariant),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              text,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
