// Entry point. Wraps the app in a Riverpod ProviderScope so providers
// declared anywhere in the tree are accessible. Everything else lives in
// app.dart.
//
// The `runApp` call is wrapped in `runZonedGuarded` so any uncaught
// async error (e.g. a stale Future from the plugin worker chain) lands
// in our logger instead of going straight to the Flutter engine's
// `[ERROR:flutter/runtime/dart_isolate.cc] Unhandled exception` line —
// the latter both looks like a crash AND prevents the catch-aware UI
// paths from running, so a blocked-connection test ended up presenting
// as "the app does nothing" even though every error-surface had a
// connection-error fallback wired up.

import 'dart:async';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'features/updates/data/background_updates.dart';
import 'core/utils/logger.dart';
import 'core/window/desktop_window.dart';

void main() {
  runZonedGuarded<void>(
    () async {
      WidgetsFlutterBinding.ensureInitialized();
      // Edge-to-edge: draw behind the (transparent) system status + nav
      // bars so the app uses the FULL screen. No-op on desktop/web. The
      // insets this exposes via `MediaQuery.padding` are already honoured
      // by the shell's floating nav + each screen's AppBar/SafeArea; the
      // bar icon brightness is kept legible per-theme in app.dart.
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
      // Framework errors → log AND keep the default console dump (which
      // is what Flutter's default `FlutterError.onError` does via
      // `presentError`). We previously gated `priorOnError` on
      // `kDebugMode`, but the prior handler IS `presentError` → that's
      // the stdout dump (RenderFlex overflows, etc.) — losing it in
      // release/profile silenced exactly the diagnostics QA needs.
      // (The red-screen widget comes from `ErrorWidget.builder`, not
      // here, so it's unaffected either way.)
      FlutterError.onError = (details) {
        log.e(
          'FlutterError: ${details.exceptionAsString()}',
          error: details.exception,
          stackTrace: details.stack,
        );
        FlutterError.presentError(details);
      };
      // Platform / engine errors that DON'T go through FlutterError —
      // PlatformException from method channels, errors in microtasks
      // scheduled by the engine outside our zone. Without this hook
      // those still surface as the `[ERROR:flutter/runtime/dart_isolate.cc]
      // Unhandled exception` line that the runZonedGuarded was meant
      // to suppress. Returning `true` marks the error as handled.
      PlatformDispatcher.instance.onError = (error, stack) {
        log.e('PlatformDispatcher error', error: error, stackTrace: stack);
        return true;
      };
      // Desktop: hide the native OS title bar before the first frame so
      // the custom WindowTitleBar can take over (no-op on mobile / web).
      await initDesktopWindow();
      // Hand WorkManager the headless entry point BEFORE the first
      // frame. The OS can start that engine at any time, including
      // while the app is not running, and it looks the callback up by
      // name — registering it later would mean a scheduled check that
      // silently does nothing until the user next opens the app.
      await registerBackgroundUpdates();
      runApp(const ProviderScope(child: NovelApp()));
    },
    (error, stack) {
      // Final catch-all for async errors that escape every other guard
      // — e.g. an unawaited Future from a fire-and-forget plugin call.
      log.e('Unhandled async error', error: error, stackTrace: stack);
    },
  );
}
