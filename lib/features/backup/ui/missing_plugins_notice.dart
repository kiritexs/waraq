// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// After a restore: the sources the backup's novels came from that this
// device does not have. One notice for both places a backup is restored
// (Settings → Backup and first-run setup), so they cannot drift.

import 'package:material_ui/material_ui.dart';

import '../../../l10n/generated/app_localizations.dart';
import '../../../widgets/app_sheet/app_sheets.dart';

/// Lists [missingPlugins] so the user knows what to install. A notice, not
/// a question: nothing to confirm, only to read — so its one button is OK.
Future<void> showMissingPluginsNotice(
  BuildContext context,
  List<String> missingPlugins,
) {
  final t = AppLocalizations.of(context);
  return showAppActionSheet<void>(
    context: context,
    title: t.backupMissingPluginsTitle,
    message: t.backupMissingPluginsBody(missingPlugins.join('\n')),
    actions: const [],
    cancelLabel: t.commonOk,
  );
}
