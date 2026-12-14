// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Starting a library update from a screen — one place for the request and
// for what the user is told, so Updates and Library say the same thing.

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/utils/logger.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../widgets/app_toast.dart';
import '../data/library_update_controller.dart';
import '../data/library_update_rules.dart';

/// Starts [request] and says what happened, as Mihon does: "updating",
/// "an update is already running", or why it cannot.
Future<void> startLibraryUpdate(
  BuildContext context,
  WidgetRef ref,
  LibraryUpdateRequest request,
) async {
  final t = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final controller = ref.read(libraryUpdateControllerProvider.notifier);
  final LibraryUpdateStart result;
  try {
    result = await controller.start(request);
  } catch (e, st) {
    log.e('[updates] could not start an update', error: e, stackTrace: st);
    messenger.showErrorToast(t.libraryUpdateStartFailed);
    return;
  }
  switch (result) {
    case LibraryUpdateStart.started:
      messenger.showInfoToast(
        request.categoryId != null
            ? t.libraryUpdateCategoryStarted
            : t.libraryUpdateStarted,
      );
    case LibraryUpdateStart.alreadyRunning:
      // The running one may be the background job, which has no Cancel of
      // its own in the shade — Stop here reaches it through the lease.
      messenger.showInfoToast(
        t.libraryUpdateAlreadyRunning,
        actionLabel: t.libraryUpdateCancel,
        onAction: () => unawaited(controller.cancel()),
      );
    case LibraryUpdateStart.downloadedOnly:
      messenger.showErrorToast(t.libraryUpdateDownloadedOnly);
  }
}
