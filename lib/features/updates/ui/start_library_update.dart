// Starting a library update from a screen — one place for the request and
// for what the user is told, so Updates and Library say the same thing.

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/utils/logger.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../widgets/app_snack_bar.dart';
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
    messenger.showErrorSnackBar(
      SnackBar(content: Text(t.libraryUpdateStartFailed)),
    );
    return;
  }
  messenger.hideCurrentSnackBar();
  switch (result) {
    case LibraryUpdateStart.started:
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            request.categoryId != null
                ? t.libraryUpdateCategoryStarted
                : t.libraryUpdateStarted,
          ),
        ),
      );
    case LibraryUpdateStart.alreadyRunning:
      // The running one may be the background job, which has no Cancel of
      // its own in the shade — Stop here reaches it through the lease.
      messenger.showSnackBar(
        SnackBar(
          content: Text(t.libraryUpdateAlreadyRunning),
          action: SnackBarAction(
            label: t.libraryUpdateCancel,
            onPressed: () => unawaited(controller.cancel()),
          ),
        ),
      );
    case LibraryUpdateStart.downloadedOnly:
      messenger.showErrorSnackBar(
        SnackBar(content: Text(t.libraryUpdateDownloadedOnly)),
      );
  }
}
