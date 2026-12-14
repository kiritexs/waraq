// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Spike 07 — can we run a JsRuntime inside a worker isolate?
//
// The plugin pipeline currently runs entirely on the main isolate
// because of a documented assumption in `js_runtime.dart` that the
// flutter_qjs fork needs main-isolate context. This spike tests that
// assumption directly: spawn a worker isolate, evaluate a non-trivial
// JS program inside it, return the result to main.
//
// If this works, Stage 2 (move the runtime pool into a worker) is
// viable. If not, we need a different strategy (different JS engine,
// or pre-parse + post-process work split).
//
// Run: flutter run -d windows -t lib/spike/07_jsruntime_in_isolate.dart

import 'dart:async';
import 'dart:isolate';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_qjs/flutter_qjs.dart';

void main() {
  runApp(const _Spike07App());
}

class _Spike07App extends StatelessWidget {
  const _Spike07App();

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Spike 07 — JsRuntime in Isolate',
      home: const _SpikeScreen(),
    );
  }
}

class _SpikeScreen extends StatefulWidget {
  const _SpikeScreen();

  @override
  State<_SpikeScreen> createState() => _SpikeScreenState();
}

class _SpikeScreenState extends State<_SpikeScreen> {
  String _status = 'Idle. Tap "Run probe".';
  String _detail = '';

  Future<void> _runProbe() async {
    setState(() {
      _status = 'Spawning worker isolate…';
      _detail = '';
    });
    final stopwatch = Stopwatch()..start();
    try {
      // Try evaluating a real-ish JS expression that exercises:
      //   - object literal allocation
      //   - regex
      //   - JSON.stringify
      // Mirrors the shape of what plugin code does in practice.
      final result = await Isolate.run(_workerJob);
      stopwatch.stop();
      setState(() {
        _status = '✅ SUCCESS — runtime ran in worker isolate';
        _detail =
            'Elapsed: ${stopwatch.elapsedMilliseconds} ms\n\n'
            'Worker returned:\n$result\n\n'
            'Conclusion: We can move the plugin pipeline into a '
            'worker isolate. Proceed with Stage 2.';
      });
    } catch (e, st) {
      stopwatch.stop();
      setState(() {
        _status = '❌ FAILURE — flutter_qjs cannot run in a worker';
        _detail =
            'Error: $e\n\n'
            'Stack:\n$st\n\n'
            'Conclusion: We cannot trivially move the runtime to a '
            'worker isolate. Need a different strategy.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Spike 07: JsRuntime in Isolate')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FilledButton(onPressed: _runProbe, child: const Text('Run probe')),
            const SizedBox(height: 24),
            Text(_status, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 16),
            Expanded(child: SingleChildScrollView(child: Text(_detail))),
          ],
        ),
      ),
    );
  }
}

/// Worker body — runs inside `Isolate.run`. Creates a flutter_qjs
/// runtime, evaluates JS, returns the result string. If flutter_qjs
/// can't initialise here (e.g. because of FFI loading assumptions),
/// the exception propagates back to main.
String _workerJob() {
  final runtime = getJavascriptRuntime();
  try {
    final result = runtime.evaluate('''
      // Mirrors what a real plugin does in the hot path.
      var arr = [];
      for (var i = 0; i < 100; i++) {
        arr.push({ id: i, name: "Item " + i, slug: "item-" + i });
      }
      var hits = arr.filter(function (x) {
        return /Item [13579]/.test(x.name);
      });
      JSON.stringify({ count: arr.length, sample: hits.slice(0, 3) });
    ''');
    if (result.isError) {
      throw Exception('JS error inside worker: ${result.stringResult}');
    }
    return result.stringResult;
  } finally {
    runtime.dispose();
  }
}
