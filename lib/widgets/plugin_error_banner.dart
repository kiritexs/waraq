// Persistent "this source is broken" MaterialBanner + a mixin that
// shows it for plugin-failure errors (ARCHITECTURE.md §20.8 +
// memory/feedback_error_ux.md).
//
// A broken plugin is a DIFFERENT signal from a transient network drop:
// retrying won't help, so instead of the snackbar+Retry / inline
// ErrorState we surface a persistent banner offering to **Disable** the
// source. It shows regardless of whether cached data is on screen
// (over content as a banner, or above the inline error body).
//
// Connection + Cloudflare errors are excluded by `isPluginError`, so
// this only fires when the plugin itself threw or returned a bad shape.

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/plugins/plugin_providers.dart';
import '../core/utils/error_messages.dart';
import '../l10n/generated/app_localizations.dart';

/// Shows (replacing any current one) the broken-plugin banner for
/// [error]. No-op when [error] isn't a plugin failure or the plugin id
/// can't be recovered. The "Disable" action flips `enabled = false` via
/// `PluginInstaller`, hides the banner, and confirms with a snackbar.
void showPluginErrorBanner(BuildContext context, Object? error) {
  final pluginId = pluginIdFromError(error);
  if (pluginId == null) return;
  final t = AppLocalizations.of(context);
  final scheme = Theme.of(context).colorScheme;
  final messenger = ScaffoldMessenger.of(context);
  // App-level container so the Disable action survives the originating
  // screen being popped while the banner is still up.
  final container = ProviderScope.containerOf(context, listen: false);

  // One banner at a time — re-erroring replaces rather than stacks.
  messenger.clearMaterialBanners();
  messenger.showMaterialBanner(
    MaterialBanner(
      backgroundColor: scheme.errorContainer,
      leading: Icon(
        Icons.extension_off_outlined,
        color: scheme.onErrorContainer,
      ),
      content: Text(
        t.pluginErrorBannerBody,
        style: TextStyle(color: scheme.onErrorContainer),
      ),
      actions: [
        TextButton(
          onPressed: () => messenger.hideCurrentMaterialBanner(),
          child: Text(t.pluginErrorDismiss),
        ),
        TextButton(
          // Read through the root ProviderContainer (captured below), NOT
          // the screen's WidgetRef: the banner lives on the app-level
          // messenger and can outlive the screen that triggered it, so a
          // Disable tap after the user navigated away would otherwise hit
          // a disposed WidgetRef. `messenger` is likewise the app-level
          // ScaffoldMessengerState, safe to use post-navigation.
          onPressed: () async {
            messenger.hideCurrentMaterialBanner();
            try {
              await container
                  .read(pluginInstallerProvider)
                  .setEnabled(pluginId, enabled: false);
              messenger.showSnackBar(
                SnackBar(content: Text(t.pluginErrorDisabled)),
              );
            } catch (_) {
              // Disable failed (DB error / plugin already gone) —
              // best-effort, don't crash the fire-and-forget callback.
            }
          },
          child: Text(t.pluginErrorDisable),
        ),
      ],
    ),
  );
}

/// Drop-in for a `ConsumerState` that watches an `AsyncValue`: call
/// [maybeShowPluginErrorBanner] from `build` and it shows the banner
/// exactly once per distinct plugin error (deduped by identity), and
/// clears its memory when the error resolves so a later, different
/// failure shows again.
mixin PluginErrorBannerMixin<T extends ConsumerStatefulWidget>
    on ConsumerState<T> {
  Object? _shownFor;

  void maybeShowPluginErrorBanner(AsyncValue<dynamic> state) {
    final err = state.error;
    if (state.hasError && !state.isLoading && isPluginError(err)) {
      if (identical(err, _shownFor)) return; // already shown for this one
      _shownFor = err;
      // Defer to post-frame — showing a banner mutates the messenger,
      // which must not happen during build.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) showPluginErrorBanner(context, err);
      });
    } else if (!state.hasError) {
      _shownFor = null;
    }
  }
}
