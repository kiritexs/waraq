// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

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

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'core/licenses/app_licenses.dart';
import 'core/utils/logger.dart';
import 'core/window/desktop_window.dart';

void main() {
  runZonedGuarded<void>(
    () async {
      WidgetsFlutterBinding.ensureInitialized();
      registerAppLicenses();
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
      // WorkManager registration used to be awaited HERE, and it cost
      // every cold start on every device: ~176 ms measured with
      // `--trace-startup`, before `runApp` had been called, so not a
      // single pixel could be drawn until it finished.
      //
      // The cost is NOT WorkManager booting — the plugin already calls
      // `WorkManager.getInstance()` from `onAttachedToEngine`, before
      // Dart `main()` runs, and `initialize()` itself is little more
      // than a SharedPreferences write. It is the platform-channel
      // round trip: `await`ing a reply from a platform thread that is
      // busy with activity startup, at the one moment it is busiest.
      //
      // The constraint it was protecting is real but narrower than the
      // old comment implied: the headless entry point must be registered
      // before anything SCHEDULES work, or the scheduled check looks up
      // a callback that was never handed over and silently does nothing.
      // It does not have to precede the first frame — the callback
      // handle is persisted, so work scheduled in an earlier session
      // still resolves without this session having registered yet.
      //
      // So it moved to the post-frame block in `app.dart`, immediately
      // before `syncUpdateSchedule`, which is the thing that actually
      // depends on it.
      runApp(const ProviderScope(child: NovelApp()));
    },
    (error, stack) {
      // Final catch-all for async errors that escape every other guard
      // — e.g. an unawaited Future from a fire-and-forget plugin call.
      log.e('Unhandled async error', error: error, stackTrace: stack);
    },
  );
}
