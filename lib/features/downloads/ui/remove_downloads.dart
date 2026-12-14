// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// "Remove download" — confirm, then delete the files. One flow for every
// chapter list, so the question, the wording and the care taken over a
// large selection are the same everywhere.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/generated/app_localizations.dart';
import '../data/download_service.dart';
import '../../../widgets/app_sheet/app_sheets.dart';

/// Asks before removing the downloads of [chapterIds], then removes them.
/// Returns whether they were removed.
///
/// [onConfirmed] runs right after the user says yes, before any file is
/// touched — a selection screen leaves selection mode there, so the bar
/// does not linger over a list that is already changing.
Future<bool> confirmAndRemoveDownloads(
  BuildContext context,
  WidgetRef ref,
  List<int> chapterIds, {
  VoidCallback? onConfirmed,
}) async {
  if (chapterIds.isEmpty) return false;
  final t = AppLocalizations.of(context);
  // Resolved before the dialog: after it, the screen may be gone, and a
  // `ref.read` on a disposed element throws.
  final service = ref.read(downloadServiceProvider.future);
  final confirmed = await confirmPermanentAction(
    context: context,
    title: t.chapterDownloadRemoveConfirmTitle,
    message: t.chapterDownloadRemoveConfirmBody,
    confirmLabel: t.chapterDownloadRemove,
    icon: Icons.delete_outline,
  );
  if (!confirmed || !context.mounted) return false;
  onConfirmed?.call();
  final svc = await service;
  for (var i = 0; i < chapterIds.length; i++) {
    await svc.remove(chapterIds[i]);
    // Yield between removals so the UI can draw and stay touchable. Each
    // one deletes a file — on Android a content-provider round trip — and
    // a few hundred selected chapters ran the whole chain without
    // returning to the event loop, which looks exactly like a hang.
    if (i < chapterIds.length - 1) await Future<void>.delayed(Duration.zero);
  }
  return true;
}
