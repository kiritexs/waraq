// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// What a screen shows when a SOURCE fails (not the network, not
// Cloudflare): a toast card, like every other message in the app. It used
// to be a red MaterialBanner pinned to the top of the app — a third way of
// telling, missed when dialogs and snackbars moved to sheets and toasts —
// that outlived its screen without saying which source it was about.
//
// Two cases:
//   - the source wrote a message for readers ("this link is from before
//     the site moved — migrate the novel"): the card says so, under the
//     source's name, and offers nothing — the source works;
//   - anything unreadable (a crash in the plugin, a malformed answer):
//     "<source> isn't responding correctly…" with a Disable source action.
//
// Connection + Cloudflare errors are excluded by `isPluginError`, so
// this only fires when the plugin itself threw or returned a bad shape.

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/plugins/plugin_providers.dart';
import '../core/utils/error_messages.dart';
import '../l10n/generated/app_localizations.dart';
import 'app_toast.dart';

/// A source's own message stays up longer: it is a sentence to read and
/// often says what to do next.
const Duration _kSourceMessageDuration = Duration(seconds: 10);

/// Shows the source-failure toast for [error]. No-op when [error] isn't a
/// plugin failure or the plugin id can't be recovered.
Future<void> showPluginErrorToast(BuildContext context, Object? error) async {
  final pluginId = pluginIdFromError(error);
  if (pluginId == null || error == null) return;
  final t = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  // App-level container so the Disable action survives the originating
  // screen being popped while the toast is still up.
  final container = ProviderScope.containerOf(context, listen: false);
  final detail = pluginErrorDetail(error);

  String name = pluginId;
  try {
    name =
        (await container.read(pluginInstallerProvider).get(pluginId))?.name ??
        pluginId;
  } catch (_) {
    // The id is a fine fallback for a name.
  }

  if (detail != null) {
    messenger.showToast(
      AppToast(
        message: '$name: $detail',
        kind: AppToastKind.error,
        icon: Icons.info_outline_rounded,
        duration: _kSourceMessageDuration,
      ),
    );
    return;
  }
  messenger.showToast(
    AppToast(
      message: '$name: ${t.pluginErrorBannerBody}',
      kind: AppToastKind.error,
      icon: Icons.extension_off_outlined,
      actionLabel: t.pluginErrorDisable,
      onAction: () async {
        try {
          await container
              .read(pluginInstallerProvider)
              .setEnabled(pluginId, enabled: false);
          messenger.showInfoToast(t.pluginErrorDisabled);
        } catch (e) {
          // Disable failed (DB error / plugin already gone): say so.
          messenger.showErrorToast(t.pluginErrorDisableFailed);
        }
      },
    ),
  );
}

/// Drop-in for a `ConsumerState` that watches an `AsyncValue`: call
/// [maybeShowPluginErrorToast] from `build` and it shows the toast
/// exactly once per distinct plugin error (deduped by identity), and
/// clears its memory when the error resolves so a later, different
/// failure shows again.
mixin PluginErrorToastMixin<T extends ConsumerStatefulWidget>
    on ConsumerState<T> {
  Object? _shownFor;

  void maybeShowPluginErrorToast(AsyncValue<dynamic> state) {
    final err = state.error;
    if (state.hasError && !state.isLoading && isPluginError(err)) {
      if (identical(err, _shownFor)) return; // already shown for this one
      _shownFor = err;
      // Defer to post-frame — showing a toast mutates the messenger,
      // which must not happen during build.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) showPluginErrorToast(context, err);
      });
    } else if (!state.hasError) {
      _shownFor = null;
    }
  }
}
