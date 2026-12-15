// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Sandboxed evaluation of untrusted plugin JS.
//
// The property under test is the SAFETY machinery, not the JS engine:
// reading a plugin's declared schema means running its entire top-level
// source, and that used to happen synchronously on the MAIN isolate with
// no timeout and no memory limit. A plugin with `while (true) {}` froze
// the UI forever — and could not even be uninstalled, because Uninstall
// lives inside the menu whose build triggered the evaluation.
//
// IMPORTANT — what these tests can and cannot cover:
// QuickJS does not initialize under `flutter test` at all (verified: even
// a bare `JsRuntime().evaluate('1 + 1')` on the main isolate fails, since
// the native FFI library isn't available to the Dart test runner). So an
// evaluation here never produces a real JS result, and the assertions
// below deliberately target only what IS reachable: that a sandbox call
// which never returns a value is bounded by its deadline, is killed, and
// leaves the calling isolate responsive throughout. Actual JS semantics
// are exercised by integration_test/plugin_pipeline_test.dart, which runs
// inside a real app build.

import 'package:flutter_test/flutter_test.dart';

import 'package:novel/core/plugins/sandboxed_eval.dart';

void main() {
  test(
    'a non-returning evaluation is bounded and does NOT hang the caller',
    () async {
      final stopwatch = Stopwatch()..start();
      final result = await evaluateSandboxed(
        'while (true) {}',
        'JSON.stringify([])',
        timeout: const Duration(seconds: 2),
      );
      stopwatch.stop();

      expect(result, isNull, reason: 'a killed evaluation declares nothing');
      // The whole point: we came back at all. Generous upper bound so this
      // is not flaky on a loaded machine — the old behaviour never returned.
      expect(
        stopwatch.elapsed,
        lessThan(const Duration(seconds: 30)),
        reason: 'the deadline must actually interrupt the evaluation',
      );
    },
    timeout: const Timeout(Duration(seconds: 90)),
  );

  test(
    'the calling isolate stays responsive while a plugin spins',
    () async {
      // Kick off an evaluation that will never return, then prove the
      // CURRENT isolate still runs work — i.e. the UI thread is free.
      final spinning = evaluateSandboxed(
        'while (true) {}',
        'JSON.stringify([])',
        timeout: const Duration(seconds: 2),
      );
      var ticks = 0;
      for (var i = 0; i < 5; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
        ticks++;
      }
      expect(ticks, 5, reason: 'main isolate kept running');
      expect(await spinning, isNull);
    },
    timeout: const Timeout(Duration(seconds: 90)),
  );

  test(
    'a failure is reported as null rather than thrown at the caller',
    () async {
      // Callers treat null as "declares nothing", which is what keeps one
      // broken plugin from taking a whole screen down.
      final result = await evaluateSandboxed(
        'throw new Error("boom");',
        'JSON.stringify([])',
        timeout: const Duration(seconds: 2),
      );
      expect(result, isNull);
    },
    timeout: const Timeout(Duration(seconds: 60)),
  );
}
