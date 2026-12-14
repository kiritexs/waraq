// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Disposing the plugin worker while it is starting.
//
// The worker spawns an isolate and waits for a handshake. Everything
// about a plugin call is bounded by a timeout EXCEPT that wait, because
// the timeout is applied to the invocation completer, which is only
// created once the handshake has resolved. So a dispose landing during
// startup used to produce the one failure a user cannot recover from or
// report: a spinner that never stops and never errors.
//
// The trigger is ordinary — open a source, navigate away before it
// finishes loading, and the provider disposing the service tears down a
// worker that is still coming up.

import 'dart:async';

import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:novel/core/database/database.dart';
import 'package:novel/core/plugins/plugin_settings_service.dart';
import 'package:novel/core/plugins/plugin_worker.dart';

void main() {
  late AppDatabase db;

  setUp(() => db = AppDatabase.forTesting(NativeDatabase.memory()));
  tearDown(() => db.close());

  PluginWorker build() =>
      PluginWorker(dio: Dio(), settings: PluginSettingsService(db));

  /// Starts a call and IMMEDIATELY attaches a handler.
  ///
  /// Without one, a call that fails before the test gets around to
  /// awaiting it is reported as an unhandled async error and fails the
  /// test for the wrong reason. Real callers await straight away; these
  /// tests deliberately do not, so they have to say so.
  Future<Object?> call(PluginWorker w) {
    return w
        .invoke(
          pluginId: 'p',
          jsCode: 'module.exports = { async getPopular() { return []; } };',
          method: 'getPopular',
          args: const [1],
          settings: const {},
        )
        .then<Object?>((v) => v, onError: (Object e) => e);
  }

  /// The JS runtime's native library is not loadable in the unit-test
  /// host, so a call that gets far enough to reach it fails with a
  /// "Failed to load dynamic library" PluginException. That is fine:
  /// these tests are about the DISPOSE path, and reaching the runtime at
  /// all proves the isolate spawned and the handshake completed.
  bool isEnvironmentalFailure(Object? e) =>
      e.toString().contains('dynamic library');

  test(
    'a call in flight when the worker is disposed FAILS, never hangs',
    () async {
      final worker = build();
      final pending = call(worker);
      // Dispose immediately — before the handshake can possibly complete.
      worker.dispose();

      // The assertion that matters is that this RESOLVES at all. A hang
      // here is the original bug, and it presents as a test that times
      // out rather than one that fails.
      final outcome = await pending.timeout(const Duration(seconds: 5));
      expect(
        outcome,
        isA<Exception>(),
        reason: 'a disposed worker must fail its in-flight call',
      );
    },
  );

  test('disposing during startup does not crash with a null check', () async {
    // The second failure mode: if the handshake DID resolve, the call
    // resumed to `_toWorker!.send` on a field dispose had just nulled,
    // and threw a raw "Null check operator used on a null value" out of
    // a plugin call — a crash rather than a handled failure.
    final worker = build();
    final pending = call(worker);
    await Future<void>.delayed(const Duration(milliseconds: 30));
    worker.dispose();

    final outcome = await pending.timeout(const Duration(seconds: 5));
    expect(
      outcome.toString(),
      isNot(contains('Null check operator')),
      reason: 'dispose must fail the call cleanly, not crash it',
    );
  });

  test('the worker restarts cleanly after a dispose', () async {
    // Dispose is not permanent: `invoke` respawns. If the teardown left
    // `_readyCompleter` in a bad state, the NEXT call would inherit the
    // failure forever and every source would be dead until restart.
    final worker = build();
    final first = call(worker);
    worker.dispose();
    await first.timeout(const Duration(seconds: 5));

    final outcome = await call(worker).timeout(const Duration(seconds: 20));
    // It either works, or it fails for its OWN reasons (the missing
    // native library, here). What it must not do is inherit the
    // previous generation's shutdown.
    expect(
      outcome.toString(),
      isNot(contains('shut down while starting')),
      reason: 'a fresh call inherited the disposed startup',
    );
    expect(
      outcome is Exception ? isEnvironmentalFailure(outcome) : true,
      isTrue,
      reason: 'unexpected failure: $outcome',
    );
    worker.dispose();
  });

  test('repeated disposes are harmless', () async {
    final worker = build()..dispose();
    expect(worker.dispose, returnsNormally);
    expect(worker.dispose, returnsNormally);
  });
}
