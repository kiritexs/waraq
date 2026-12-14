// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// JS runtime wrapper around `flutter_qjs` (tachibana-shin fork).
// Stateful — one runtime per plugin invocation. Holds a long-lived
// `JavascriptRuntime` that supports channel registration (for the
// `app.*` host API set up in Phase 2.2–2.4) and explicit disposal.
//
// Runs on the **main isolate**. The spec calls for an isolate per
// invocation, but the channel callbacks (e.g., `app.request`) need to
// call Dio which lives in the main isolate. Bidirectional isolate
// comms would add ~150 lines of port plumbing. Real-world scrape CPU
// work is < 100 ms on typical hardware, so this should rarely cause
// UI jank.

import 'dart:async';

import 'package:flutter_qjs/flutter_qjs.dart';

/// Sendable result of a JS evaluation. Mirrors `flutter_qjs`'s
/// `JsEvalResult` minus the raw JS handles.
class JsResult {
  const JsResult({
    required this.stringResult,
    required this.isError,
    required this.isPromise,
  });

  factory JsResult.fromJsEval(JsEvalResult e) => JsResult(
    stringResult: e.stringResult,
    isError: e.isError,
    isPromise: e.isPromise,
  );

  /// `toString()` of the JS value, or the error message if [isError].
  /// Plugin contract: methods stringify their result with
  /// `JSON.stringify(...)` so this is typically a JSON string.
  final String stringResult;

  /// True when JS evaluation threw. [stringResult] is the error text.
  final bool isError;

  /// True when the result is an unresolved Promise. `evaluateAsync` will
  /// resolve it; `evaluate` returns the Promise object as-is.
  final bool isPromise;

  @override
  String toString() =>
      'JsResult(${isError ? "ERROR" : "OK"}${isPromise ? " promise" : ""}: $stringResult)';
}

/// Thrown by [JsRuntime.evaluateOrThrow] when [JsResult.isError].
class JsException implements Exception {
  JsException(this.message);
  final String message;
  @override
  String toString() => 'JsException: $message';
}

/// Signature for a Dart channel handler. The argument is the parsed JSON
/// payload sent by JS via `sendMessage(channelName, JSON.stringify(args))`.
typedef JsChannelHandler = FutureOr<void> Function(dynamic args);

/// The longest a single UNINTERRUPTED stretch of plugin JS may run, in
/// milliseconds, before QuickJS aborts it.
///
/// A budget for one synchronous SLICE, not for a whole call. The fork
/// restarts this clock at the start of every `evaluate` AND every
/// `executePendingJob` (`js_begin_call` in cxx/ffi.cpp), so a plugin that
/// does many short bursts of JS between network waits is never touched.
/// Only code that refuses to yield — `while (true) {}` — runs into it.
///
/// Generous on purpose. On Android the fork measures with `clock()`,
/// which is PROCESS CPU time summed over every thread, so a busy device
/// can read up to several times faster than the wall clock. Real plugin
/// slices (compiling the source, a regex pass over a large chapter) take
/// milliseconds to a second or two; 15 s of CPU leaves a wide margin for
/// those while still catching a runaway in seconds rather than never.
const int kJsSliceTimeoutMs = 15000;

/// Builds a QuickJS runtime that can actually stop runaway plugin code.
///
/// THE ONE PLACE runtimes are made. Every one used to come from the
/// fork's `getJavascriptRuntime()`, which constructs `QuickJsRuntime2()`
/// with no `timeout` — the native side then gets 0, and its interrupt
/// handler (`op->timeout && ...`) can never fire. So a plugin that span
/// in a synchronous loop held its runtime for good. In the shared plugin
/// worker that meant every later call to EVERY source queued behind it
/// and timed out until the app was restarted: one bad plugin took the
/// whole app's sources down.
///
/// With a timeout, QuickJS throws an "interrupted" error out of the
/// stuck evaluation and the runtime stays usable. That is strictly
/// better than killing the isolate, which cannot pre-empt a thread that
/// is inside native QuickJS code: it releases the CALLER, but the thread
/// keeps burning a core until the process exits.
JavascriptRuntime newPluginJsRuntime() {
  final runtime = QuickJsRuntime2(timeout: kJsSliceTimeoutMs);
  // What `getJavascriptRuntime()` did besides constructing it. Without
  // this, Promises are never settled and every async plugin method hangs.
  runtime.enableHandlePromises();
  return runtime;
}

/// JS runtime façade. Lifecycle:
///
/// ```dart
/// final rt = JsRuntime();
/// await setupAppRequest(rt, dio, pluginId: 'my_source');
/// final r = await rt.evaluateOrThrow(pluginJs);
/// // ...
/// rt.dispose();
/// ```
class JsRuntime {
  JsRuntime() : _runtime = newPluginJsRuntime();

  final JavascriptRuntime _runtime;
  bool _disposed = false;

  /// Synchronous eval. Returns the result without resolving Promises.
  /// Use [evaluateAsync] when the JS may return a Promise.
  JsResult evaluate(String code) {
    _checkAlive();
    return JsResult.fromJsEval(_runtime.evaluate(code));
  }

  /// Promise-aware eval — awaits any returned Promise.
  Future<JsResult> evaluateAsync(String code) async {
    _checkAlive();
    return JsResult.fromJsEval(await _runtime.evaluateAsync(code));
  }

  /// Convenience: evaluate and throw [JsException] on error.
  Future<JsResult> evaluateOrThrow(String code) async {
    final result = await evaluateAsync(code);
    if (result.isError) throw JsException(result.stringResult);
    return result;
  }

  /// Register a channel — JS calls `sendMessage(name, args)` to invoke.
  /// Used by the `app.*` host API setup helpers (`setupAppRequest`,
  /// `setupAppParseHtml`, `setupAppUtils`).
  void registerChannel(String name, JsChannelHandler handler) {
    _checkAlive();
    _runtime.onMessage(name, (args) async {
      await handler(args);
    });
  }

  /// Pump the JS event loop once. Returns the number of pending jobs
  /// processed. The flutter_qjs fork's `evaluateAsync` doesn't actually
  /// resolve Promises (just `Future.value(evaluate(...))`), so callers
  /// that fire async JS need to pump manually until completion. Used by
  /// PluginService.
  int executePendingJob() {
    _checkAlive();
    return _runtime.executePendingJob();
  }

  /// Releases native resources. Safe to call multiple times.
  void dispose() {
    if (_disposed) return;
    _runtime.dispose();
    _disposed = true;
  }

  void _checkAlive() {
    if (_disposed) {
      throw StateError('JsRuntime is disposed; cannot evaluate.');
    }
  }
}
