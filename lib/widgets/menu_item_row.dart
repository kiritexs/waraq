// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// The content of a popup-menu item: an icon and its words.
//
// Shared so every overflow menu in the app lines its items up the same
// way (icon size, gap, wrapping) — the reader's top bar and History rows
// first; other menus still build the same row inline (see the batch-2
// todo's Spotted list).

import 'package:material_ui/material_ui.dart';

import '../core/theme/spacing.dart';

class MenuItemRow extends StatelessWidget {
  const MenuItemRow({
    super.key,
    required this.icon,
    required this.label,
    this.color,
  });

  final IconData icon;
  final String label;

  /// Icon and text colour — for a destructive item; null follows the menu.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: color),
        const SizedBox(width: AppSpacing.md),
        Flexible(
          child: Text(
            label,
            style: color == null ? null : TextStyle(color: color),
          ),
        ),
      ],
    );
  }
}
