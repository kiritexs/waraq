// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Phase 0.1 spike — verify flutter_qjs (tachibana-shin fork) works.
//
// Run with:
//   flutter run -d windows -t lib/spike/01_js_engine.dart
//
// On launch the app auto-runs a series of JS evaluations against a real
// QuickJS runtime. Results print to stdout AND render in the UI.
//
// Note: this fork exposes a `JavascriptRuntime` abstraction (similar to
// flutter_js's API style), not the original `FlutterQjs` class. Under
// the hood it still uses QuickJS on every platform via FFI, so our
// same-engine-everywhere requirement holds.
//
// This file lives under lib/spike/ and will be deleted before v1 ships.

import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_qjs/flutter_qjs.dart';

void main() => runApp(const SpikeApp());

class SpikeApp extends StatelessWidget {
  const SpikeApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      title: 'Phase 0.1 — JS Engine Smoke Test',
      home: SpikeHome(),
    );
  }
}

class SpikeHome extends StatefulWidget {
  const SpikeHome({super.key});

  @override
  State<SpikeHome> createState() => _SpikeHomeState();
}

class _SpikeHomeState extends State<SpikeHome> {
  final List<String> _log = [];
  bool _running = false;

  void _print(String line) {
    // ignore: avoid_print
    print('[spike] $line');
    if (mounted) setState(() => _log.add(line));
  }

  Future<void> _runTests() async {
    if (_running) return;
    setState(() {
      _running = true;
      _log.clear();
    });
    _print('--- Phase 0.1 starting ---');

    JavascriptRuntime? runtime;
    var passed = 0;
    var failed = 0;

    try {
      runtime = getJavascriptRuntime();
      _print('OK runtime created (${runtime.getEngineInstanceId()})');
      passed++;

      // Test 1: simple arithmetic
      var r = runtime.evaluate('1 + 1');
      if (r.stringResult == '2' && !r.isError) {
        _print('OK 1 + 1 = ${r.stringResult}');
        passed++;
      } else {
        _print('FAIL 1 + 1: "${r.stringResult}" (isError=${r.isError})');
        failed++;
      }

      // Test 2: string
      r = runtime.evaluate('"hello"');
      if (r.stringResult == 'hello' && !r.isError) {
        _print('OK string returns "hello"');
        passed++;
      } else {
        _print('FAIL string: "${r.stringResult}"');
        failed++;
      }

      // Test 3: object via JSON.stringify
      r = runtime.evaluate('JSON.stringify({ name: "test", value: 42 })');
      if (!r.isError &&
          r.stringResult.contains('"name":"test"') &&
          r.stringResult.contains('"value":42')) {
        _print('OK object: ${r.stringResult}');
        passed++;
      } else {
        _print('FAIL object: "${r.stringResult}"');
        failed++;
      }

      // Test 4: array
      r = runtime.evaluate('JSON.stringify([1, 2, 3])');
      if (!r.isError && r.stringResult == '[1,2,3]') {
        _print('OK array: ${r.stringResult}');
        passed++;
      } else {
        _print('FAIL array: "${r.stringResult}"');
        failed++;
      }

      // Test 5: function call
      r = runtime.evaluate('''
        function add(a, b) { return a + b; }
        add(40, 2);
      ''');
      if (!r.isError && r.stringResult == '42') {
        _print('OK function: add(40, 2) = ${r.stringResult}');
        passed++;
      } else {
        _print('FAIL function: "${r.stringResult}"');
        failed++;
      }

      // Test 6: ES6 features (arrow, template literal, spread)
      r = runtime.evaluate('''
        const sum = (...nums) => nums.reduce((a, b) => a + b, 0);
        `total = \${sum(1, 2, 3, 4, 5)}`;
      ''');
      if (!r.isError && r.stringResult == 'total = 15') {
        _print('OK ES6: ${r.stringResult}');
        passed++;
      } else {
        _print('FAIL ES6: "${r.stringResult}"');
        failed++;
      }

      // Test 7: syntax error must flag isError
      r = runtime.evaluate('this is not valid javascript {{{');
      if (r.isError) {
        final firstLine = r.stringResult.split('\n').first;
        _print('OK syntax error caught: $firstLine');
        passed++;
      } else {
        _print('FAIL syntax error did not flag isError');
        failed++;
      }
    } catch (e, st) {
      _print('FATAL $e');
      _print(st.toString().split('\n').take(5).join('\n'));
      failed++;
    } finally {
      try {
        runtime?.dispose();
        _print('OK runtime disposed cleanly');
        passed++;
      } catch (e) {
        _print('FAIL dispose: $e');
        failed++;
      }

      _print('');
      _print('=== Phase 0.1 RESULT: $passed passed, $failed failed ===');

      if (mounted) setState(() => _running = false);
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _runTests());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Phase 0.1 — JS Engine Smoke'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Re-run',
            onPressed: _running ? null : _runTests,
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: SingleChildScrollView(
          child: SelectableText(
            _log.join('\n'),
            style: const TextStyle(
              fontFamily: 'monospace',
              fontSize: 14,
              height: 1.5,
            ),
          ),
        ),
      ),
    );
  }
}
