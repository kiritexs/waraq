// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Runs untrusted plugin JS in a THROWAWAY isolate with a hard deadline.
//
// THE PROBLEM THIS EXISTS TO SOLVE
// -------------------------------
// Reading a plugin's declared `settings` / `filters` means executing its
// entire top-level source — it is a JS file, so getting at an exported
// array runs everything above it. That used to happen synchronously on the
// MAIN isolate, and `plugin_service` even carried a comment admitting it
// ("still runs on main; cheap after the first time").
//
// It is only cheap for a well-behaved plugin. Plugins are untrusted
// third-party code. A plugin with a top-level `while (true) {}` froze the
// UI thread permanently — and worst of all it could not be UNINSTALLED,
// because the Uninstall action lives inside the very menu whose build
// triggered the evaluation.
//
// (The note that used to be here said the engine "gives us no lever" to
// stop such a loop. It does: the fork's `getJavascriptRuntime()` simply
// never pulled it, passing `timeout = 0`. Runtimes now come from
// `newPluginJsRuntime()`, which sets a slice timeout so QuickJS aborts a
// runaway loop with `InternalError: interrupted` — verified on real
// QuickJS. That interrupt is now what stops the loop; the isolate below
// remains as the second line of defence.)
//
// THE FIX
// -------
// Evaluate in a short-lived isolate we OWN the handle to, and hold it to a
// wall-clock deadline. On expiry we `kill(priority: immediate)`. Be clear
// about what that buys: it releases the CALLER, but Dart cannot pre-empt a
// thread that is inside native QuickJS code, so on its own it would leave
// that thread spinning. The runtime's slice timeout is what actually ends
// the loop; this deadline guarantees the caller is never held past it. The UI thread is never
// involved, so the worst a hostile plugin achieves is its own schema
// failing to load, and every other control (including Uninstall) stays
// responsive.
//
// Deliberately NO host APIs are installed in this runtime: schema
// declaration must be a static literal, so plugin code evaluated here has
// no network, no database, and no filesystem reach.

import 'dart:async';
import 'dart:isolate';

import '../js_engine/js_runtime.dart';
import '../utils/logger.dart';

/// How long a plugin gets to declare its schema before we kill it. Real
/// plugins finish in milliseconds; this only ever trips on a runaway.
const Duration kSandboxedEvalTimeout = Duration(seconds: 5);

/// Arguments for the isolate entry point — must be a simple sendable.
class _EvalRequest {
  const _EvalRequest(this.reply, this.jsCode, this.expression);
  final SendPort reply;
  final String jsCode;
  final String expression;
}

/// Evaluates [jsCode], then evaluates [expression] and returns its string
/// result — both inside a fresh, host-API-less runtime in its own isolate.
///
/// Returns null when the plugin errored, the isolate could not start, or
/// the deadline expired. Callers treat null as "declares nothing", which
/// keeps a broken plugin from taking a screen down with it.
Future<String?> evaluateSandboxed(
  String jsCode,
  String expression, {
  Duration timeout = kSandboxedEvalTimeout,
}) async {
  final receive = ReceivePort();
  Isolate? isolate;
  try {
    isolate = await Isolate.spawn(
      _sandboxEntry,
      _EvalRequest(receive.sendPort, jsCode, expression),
      // Errors are reported to us rather than taking down the app; a
      // plugin that throws at top level is a normal outcome here.
      errorsAreFatal: false,
      debugName: 'plugin-sandbox',
    );
    final result = await receive.first.timeout(timeout);
    return result is String ? result : null;
  } on TimeoutException {
    log.w(
      '[sandbox] plugin evaluation exceeded ${timeout.inSeconds}s — killed',
    );
    return null;
  } catch (e) {
    log.w('[sandbox] plugin evaluation failed: $e');
    return null;
  } finally {
    // Unconditional: on the happy path this reaps an isolate that has
    // already finished, and on timeout it is what actually stops a
    // spinning loop. `immediate` because a runaway never yields.
    isolate?.kill(priority: Isolate.immediate);
    receive.close();
  }
}

/// Isolate entry point. Sends back the string result, or null on any
/// failure. Never throws across the port.
void _sandboxEntry(_EvalRequest request) {
  final runtime = JsRuntime();
  try {
    final prelude = runtime.evaluate('globalThis.module = { exports: {} };');
    if (prelude.isError) {
      request.reply.send(null);
      return;
    }
    final loaded = runtime.evaluate(request.jsCode);
    if (loaded.isError) {
      request.reply.send(null);
      return;
    }
    final stringified = runtime.evaluate(request.expression);
    request.reply.send(stringified.isError ? null : stringified.stringResult);
  } catch (_) {
    request.reply.send(null);
  } finally {
    runtime.dispose();
  }
}
