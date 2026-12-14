// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// One tri-state choice as a single tappable row: ignored / included /
// excluded. Shared by the library filter sheet and the category pickers
// for library updates and new-chapter downloads.

import 'package:material_ui/material_ui.dart';

import '../core/settings/app_settings_service.dart';
import '../l10n/generated/app_localizations.dart';
import 'app_panel.dart';

/// A checkbox can only express two of the three states, so the state is
/// carried by the ICON: blank / check / cross. That keeps each choice to
/// one tap target and one line, which is what makes it affordable to offer
/// several of them.
class TriStateRow extends StatelessWidget {
  const TriStateRow({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final TriState value;
  final ValueChanged<TriState> onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (icon, color) = switch (value) {
      // Not `outline`: a control needs 3:1 against its background, and the
      // hairline border colour is 1.22:1.
      TriState.ignored => (
        Icons.check_box_outline_blank,
        scheme.onSurfaceVariant,
      ),
      TriState.included => (Icons.check_box_outlined, scheme.primary),
      // Distinct GLYPH, not just a distinct colour — "exclude" has to be
      // legible without relying on colour vision.
      TriState.excluded => (Icons.disabled_by_default_outlined, scheme.error),
    };
    final t = AppLocalizations.of(context);
    // The glyph carries the state on screen; a screen reader gets it as the
    // row's value — otherwise "Reading" sounds the same included, excluded
    // or not set.
    final stateLabel = switch (value) {
      TriState.ignored => t.triStateIgnored,
      TriState.included => t.triStateIncluded,
      TriState.excluded => t.triStateExcluded,
    };
    return MergeSemantics(
      child: Semantics(
        value: stateLabel,
        child: AppPanel(
          children: [
            AppListRow(
              title: label,
              leading: ExcludeSemantics(
                child: Icon(icon, size: 22, color: color),
              ),
              onTap: () => onChanged(value.next),
            ),
          ],
        ),
      ),
    );
  }
}
