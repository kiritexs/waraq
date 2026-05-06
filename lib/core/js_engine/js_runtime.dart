// JS runtime wrapper around `flutter_qjs` (tachibana-shin fork).
// Stateful — one runtime per plugin invocation. Holds a long-lived
// `JavascriptRuntime` that supports channel registration (for the
// `app.*` host API set up in Phase 2.2–2.4) and explicit disposal.
//
// Runs on the **main isolate**. ARCHITECTURE.md §5 specs an isolate per
// invocation, but the channel callbacks (e.g., `app.request`) need to
// call Dio which lives in the main isolate. Bidirectional isolate
// comms would add ~150 lines of port plumbing. Real-world scrape CPU
// work is < 100 ms on typical hardware, so this should rarely cause
// UI jank. See WORK.md backlog for the isolate deferral note.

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
  JsRuntime() : _runtime = getJavascriptRuntime();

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
