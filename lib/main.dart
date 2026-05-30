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

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'core/utils/logger.dart';

void main() {
  runZonedGuarded<void>(
    () {
      WidgetsFlutterBinding.ensureInitialized();
      // Route Flutter framework errors through our logger so they aren't
      // lost in release mode. In debug we still want the framework's
      // default red-screen handler to fire afterwards.
      final priorOnError = FlutterError.onError;
      FlutterError.onError = (details) {
        log.e(
          'FlutterError: ${details.exceptionAsString()}',
          error: details.exception,
          stackTrace: details.stack,
        );
        if (kDebugMode) priorOnError?.call(details);
      };
      runApp(const ProviderScope(child: NovelApp()));
    },
    (error, stack) {
      // Catch-all for async errors that escape every other guard —
      // e.g. an unawaited Future from a fire-and-forget plugin call. Log
      // them so they're visible in our log stream but don't surface as
      // a hard crash to the user.
      log.e('Unhandled async error', error: error, stackTrace: stack);
    },
  );
}
