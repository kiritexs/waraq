// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Off-isolate plugin pipeline.
//
// Before this file, every plugin call ran on the main isolate:
//   - JS engine spin-up + plugin source parse (~100 KB of JS)
//   - HTML parsing via package:html (200-500 KB DOM trees)
//   - JS regex passes on chapter HTML
// Anything CPU-bound froze the UI for seconds. Even with the runtime
// pool + chunked-await mitigations, big plugins like KolNovel still
// stalled the main isolate when fetching novel details.
//
// This module spawns a single long-lived **worker isolate** that
// hosts the entire plugin pipeline:
//   - The `JsRuntime` pool (one runtime per plugin)
//   - The `app.*` host API (`request` / `parseHtml` / `utils` / `settings`)
//   - The invocation pump loop
//
// Communication is bidirectional over Dart SendPort/ReceivePort:
//
//   Main ↔ Worker
//   ─────────────
//   main → worker:  'invoke' (start a method call)
//                   'hostResponse' (reply to a host-API request)
//                   'shutdown' (tear down)
//   worker → main:  'ready' (initial handshake with the worker's SendPort)
//                   'result' (invocation done — success or error)
//                   'hostRequest' (worker needs main to do a host call:
//                                  Dio fetch, settings DB write)
//
// `app.parseHtml` runs locally in the worker — `package:html` is pure
// Dart and works on any isolate.  `app.utils.*` is pure JS, no host
// bouncing needed.  `app.settings.get` reads from the snapshot sent
// at invoke time (so cheap reads don't bounce back to main).  Only
// `app.request` and `app.settings.set` round-trip back to main.
//
// Messages are encoded as `Map<String, dynamic>` rather than sealed
// classes because Dart's isolate transfer guarantees JSON-shape values
// but not arbitrary object identity.

import 'dart:async';
import 'dart:convert';
import 'dart:isolate';

import 'package:dio/dio.dart';
import 'package:flutter_qjs/flutter_qjs.dart';
import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html_parser;

import '../js_engine/js_runtime.dart' show newPluginJsRuntime;
import '../network/url_guard.dart';
import '../utils/logger.dart';
import 'plugin_service.dart' show PluginException;
import 'plugin_settings_service.dart';
import '../network/guarded_fetch.dart';

// ─── Main-side proxy ───────────────────────────────────────────────

/// Wall-clock ceiling for a single plugin method call. Sources are
/// scraped over the network from phones on bad connections, so this is
/// deliberately generous — it exists to turn "hangs forever" into a real
/// error, not to enforce a performance budget.
const Duration kPluginInvokeTimeout = Duration(seconds: 90);

/// Thin proxy around the worker isolate. PluginService delegates
/// every `_invoke` call here.
///
/// Lifecycle:
///   - First `invoke` call spawns the worker isolate (lazy).
///   - Worker stays alive for the rest of the app session.
///   - `dispose` tears it down.
class PluginWorker {
  PluginWorker({required Dio dio, required PluginSettingsService settings})
    : _dio = dio,
      _settings = settings;

  final Dio _dio;
  final PluginSettingsService _settings;

  Isolate? _isolate;
  SendPort? _toWorker;
  ReceivePort? _fromWorker;
  Completer<void>? _readyCompleter;

  /// Incremented on every dispose, so an in-flight spawn can tell that
  /// the worker it is building has already been thrown away.
  int _generation = 0;

  // Pending main-side completers for invocations.
  final Map<int, Completer<dynamic>> _invocations = {};
  int _invocationSeq = 0;

  // Liveness pings in flight, keyed by id.
  final Map<int, Completer<void>> _pendingPings = {};
  int _pingSeq = 0;

  /// The check already running, so several calls timing out together
  /// share one ping instead of each recycling the worker.
  Future<void>? _livenessCheck;

  /// Spawn the worker isolate on first use. Subsequent calls are
  /// instant.
  Future<void> _ensureStarted() async {
    if (_readyCompleter != null) return _readyCompleter!.future;
    final completer = _readyCompleter = Completer<void>();
    // Which startup this is. `dispose()` bumps it, so a spawn that
    // returns AFTER a dispose can tell that its isolate is already
    // unwanted instead of installing itself over the torn-down state.
    final generation = ++_generation;
    final port = _fromWorker = ReceivePort();
    port.listen(_handleFromWorker);
    Isolate spawned;
    try {
      spawned = await Isolate.spawn(
        _pluginWorkerEntryPoint,
        port.sendPort,
        debugName: 'plugin-worker',
      );
    } catch (e) {
      // A failed spawn used to leave `_readyCompleter` pending FOREVER, so
      // every later plugin call awaited a handshake that could never
      // arrive — the app looked alive but no source ever loaded, silently.
      // Tear the half-built state down so the next call retries cleanly.
      if (_generation == generation) {
        _fromWorker?.close();
        _fromWorker = null;
        _readyCompleter = null;
      }
      if (!completer.isCompleted) {
        completer.completeError(
          PluginException(
            pluginId: '<worker>',
            message: 'Could not start the plugin engine: $e',
          ),
        );
        // Same reason as in `dispose`: the rethrow below is what the
        // caller actually sees, so this completer's own error has no
        // listener and would be reported as unhandled.
        completer.future.ignore();
      }
      rethrow;
    }
    if (_generation != generation) {
      // Disposed while we were spawning. Kill the isolate we just
      // created rather than leaving it running with nothing holding a
      // reference to it — a leaked plugin worker keeps a whole QuickJS
      // runtime alive for the life of the process.
      spawned.kill(priority: Isolate.immediate);
      // `dispose` already completed this completer with an error, and
      // awaiting it below propagates that to the caller.
      return completer.future;
    }
    _isolate = spawned;
    // NOT `_readyCompleter!` — dispose may have nulled the field while
    // this was in flight, and the null-check operator would crash the
    // caller instead of failing it cleanly.
    return completer.future;
  }

  /// Send a method invocation to the worker. Returns the JSON-decoded
  /// result, or throws [PluginException] on failure.
  Future<dynamic> invoke({
    required String pluginId,
    required String jsCode,
    required String method,
    required List<dynamic> args,
    required Map<String, String> settings,
  }) async {
    await _ensureStarted();
    // The worker can be disposed while the handshake is in flight.
    // `_toWorker!` here used to throw a raw "Null check operator used on
    // a null value" out of a plugin call — a crash rather than a
    // failure, in a path the user reaches by navigating away from a
    // source page while it is still loading.
    final port = _toWorker;
    if (port == null) {
      throw PluginException(
        pluginId: pluginId,
        message: 'The plugin engine was shut down before this call ran.',
      );
    }
    final reqId = ++_invocationSeq;
    final completer = Completer<dynamic>();
    _invocations[reqId] = completer;
    port.send({
      'kind': 'invoke',
      'reqId': reqId,
      'pluginId': pluginId,
      'jsCode': jsCode,
      'method': method,
      'args': args,
      'settings': settings,
    });
    // Bound every plugin call. Nothing in this codebase used to time out,
    // so a plugin that never replied (an unresolved Promise, a source that
    // accepts the connection then goes silent) left the caller's spinner
    // turning forever with no error and no way back. Generous enough for a
    // genuinely slow source; the pending entry is dropped either way so
    // `_invocations` can't grow without bound.
    return completer.future
        .timeout(
          kPluginInvokeTimeout,
          onTimeout: () {
            // A timeout used to throw and stop there. That is fine for a
            // source that is merely slow — but a plugin stuck in a
            // SYNCHRONOUS loop (`while (true) {}`) holds the one shared
            // worker isolate for good, so every later call to EVERY
            // source queued behind it and timed out too, until the app
            // was restarted. One bad plugin took the whole app's sources
            // down. Find out which case this is before deciding anything.
            unawaited(_checkWorkerAlive());
            throw PluginException(
              pluginId: pluginId,
              message:
                  'This source took longer than '
                  '${kPluginInvokeTimeout.inSeconds}s to respond.',
            );
          },
        )
        .whenComplete(() => _invocations.remove(reqId));
  }

  /// How long a live worker gets to answer a ping. Generous: a worker
  /// that is mid-way through a long but FINITE synchronous parse should
  /// not be mistaken for a stuck one.
  static const Duration kPingTimeout = Duration(seconds: 5);

  /// Recycles the worker if, and only if, it has stopped answering.
  ///
  /// Killing on every timeout would be wrong: a source that is slow on a
  /// bad network is awaiting an async host call, the worker's event loop
  /// is free, and killing it would fail every OTHER plugin's healthy
  /// in-flight call as collateral. So ask first. A worker that answers
  /// is alive, and only the one call failed. A worker that cannot answer
  /// is wedged — nothing on it can complete — so recycling costs nothing
  /// that was not already lost, and the next call gets a fresh one.
  Future<void> _checkWorkerAlive() {
    // Checked out here, not inside the closure: a closure that returned
    // before its first await would run its `finally` — clearing
    // `_livenessCheck` — BEFORE `??=` stored it, leaving a finished check
    // in the field and the watchdog silenced for the rest of the session.
    final port = _toWorker;
    if (port == null) return Future.value(); // torn down; next call respawns
    return _livenessCheck ??= () async {
      try {
        final id = ++_pingSeq;
        final pong = Completer<void>();
        _pendingPings[id] = pong;
        port.send({'kind': 'ping', 'id': id});
        try {
          await pong.future.timeout(kPingTimeout);
        } on TimeoutException {
          _pendingPings.remove(id);
          log.w(
            '[plugin-worker] worker did not answer a ping within '
            '${kPingTimeout.inSeconds}s — a plugin is stuck in a '
            'synchronous loop. Recycling the worker.',
          );
          dispose();
        }
      } finally {
        _livenessCheck = null;
      }
    }();
  }

  /// Tear down the worker isolate. After this, `invoke` will respawn
  /// on next use.
  void dispose() {
    _generation++;
    try {
      _toWorker?.send({'kind': 'shutdown'});
    } catch (_) {}
    _isolate?.kill(priority: Isolate.immediate);
    _isolate = null;
    _fromWorker?.close();
    _fromWorker = null;
    _toWorker = null;
    // FAIL the handshake rather than orphaning it. Nulling the field
    // left anything awaiting `_ensureStarted` waiting forever — and
    // that wait is not covered by the invocation timeout, which is only
    // applied after the handshake resolves. The symptom was a spinner
    // that never stopped and never errored.
    final pendingStart = _readyCompleter;
    _readyCompleter = null;
    if (pendingStart != null && !pendingStart.isCompleted) {
      pendingStart.completeError(
        PluginException(
          pluginId: '<worker>',
          message: 'The plugin engine was shut down while starting.',
        ),
      );
      // Nobody is listening YET — `_ensureStarted` only returns this
      // future after the spawn await resumes, so completing it with an
      // error here surfaces as an UNHANDLED async error before the
      // caller ever gets a chance to catch it. `ignore()` marks it
      // handled without stopping the real listener from receiving it.
      pendingStart.future.ignore();
    }
    // Fail any pending invocations.
    for (final c in _invocations.values) {
      if (!c.isCompleted) {
        c.completeError(
          PluginException(
            pluginId: '?',
            message: 'PluginWorker was disposed mid-invocation',
          ),
        );
      }
    }
    _invocations.clear();
    for (final ping in _pendingPings.values) {
      if (!ping.isCompleted) ping.complete();
    }
    _pendingPings.clear();
  }

  void _handleFromWorker(dynamic raw) {
    if (raw is! Map) return;
    final kind = raw['kind'];
    switch (kind) {
      case 'ready':
        _toWorker = raw['port'] as SendPort;
        _readyCompleter?.complete();
        break;
      case 'result':
        _handleResult(raw);
        break;
      case 'hostRequest':
        // Fire-and-forget — `_handleHostRequest` schedules the work
        // on the main isolate and posts the result back to the worker
        // when done. The worker's JS pump waits for the response.
        unawaited(_handleHostRequest(raw));
        break;
      case 'pong':
        final id = raw['id'];
        if (id is int) _pendingPings.remove(id)?.complete();
        break;
      case 'workerWarning':
        log.w('[plugin-worker] ${raw['message']}');
        break;
      default:
        log.w('[plugin-worker] unknown message kind from worker: $kind');
    }
  }

  void _handleResult(Map raw) {
    final reqId = raw['reqId'] as int;
    final completer = _invocations.remove(reqId);
    if (completer == null || completer.isCompleted) return;
    final error = raw['error'];
    if (error != null) {
      completer.completeError(
        PluginException(
          pluginId: (raw['pluginId'] as String?) ?? '?',
          message: error.toString(),
        ),
      );
      return;
    }
    final jsonResult = raw['result'] as String?;
    if (jsonResult == null) {
      completer.complete(null);
      return;
    }
    try {
      completer.complete(jsonDecode(jsonResult));
    } on FormatException catch (e) {
      completer.completeError(
        PluginException(
          pluginId: (raw['pluginId'] as String?) ?? '?',
          message: 'Plugin returned non-JSON: ${e.message}',
        ),
      );
    }
  }

  /// Worker → main host-API bridge. Handles `request` (Dio call) and
  /// `settings.set` (DB write). Posts the result back to the worker
  /// via the same SendPort.
  Future<void> _handleHostRequest(Map raw) async {
    final reqId = raw['reqId'] as int;
    final method = raw['method'] as String;
    final args = (raw['args'] as Map?)?.cast<String, dynamic>() ?? const {};
    final pluginId = (raw['pluginId'] as String?) ?? '?';
    try {
      switch (method) {
        case 'request':
          final url = (args['url'] as String?) ?? '';
          final opts =
              (args['opts'] as Map?)?.cast<String, dynamic>() ?? const {};
          final reqMethod = (opts['method'] as String?)?.toUpperCase() ?? 'GET';
          final headers = sanitizePluginHeaders(
            (opts['headers'] as Map?)?.cast<String, dynamic>(),
          );
          final body = opts['body'];
          // SSRF guard, re-run on EVERY redirect hop — untrusted plugin
          // code must not reach file://, localhost, the LAN, or
          // cloud-metadata, and a 302 used to slip past the one-shot
          // check because Dio followed it below the interceptor chain.
          final Response<String> response;
          try {
            response = await guardedFetch<String>(
              _dio,
              url,
              data: body,
              options: Options(
                method: reqMethod,
                headers: headers,
                extra: {'pluginId': pluginId},
                validateStatus: (s) => s != null && s < 600,
              ),
            );
          } on BlockedRedirectException catch (e) {
            _toWorker?.send({
              'kind': 'hostResponse',
              'reqId': reqId,
              'error': e.reason,
            });
            break;
          }
          final data = response.data ?? '';
          if (data.length > kMaxPluginResponseBytes) {
            _toWorker?.send({
              'kind': 'hostResponse',
              'reqId': reqId,
              'error':
                  'Response too large (${data.length} bytes > '
                  '$kMaxPluginResponseBytes)',
            });
            break;
          }
          // Return the body as a primitive string. (We previously wrapped
          // it in a boxed `String` to expose `.status`, but that broke
          // large-page parsing: `JSON.stringify` of a boxed String in
          // QuickJS truncated the HTML passed to app.parseHtml, so deep
          // content like the chapter list was lost. Plugins detect
          // failures via the body, so the status isn't needed.)
          _toWorker?.send({
            'kind': 'hostResponse',
            'reqId': reqId,
            'result': data,
          });
          break;
        case 'settings.set':
          final key = (args['key'] as String?) ?? '';
          final value = (args['value'] as String?) ?? '';
          await _settings.setOne(pluginId, key, value);
          _toWorker?.send({
            'kind': 'hostResponse',
            'reqId': reqId,
            'result': '',
          });
          break;
        default:
          _toWorker?.send({
            'kind': 'hostResponse',
            'reqId': reqId,
            'error': 'Unknown host method: $method',
          });
      }
    } catch (e) {
      _toWorker?.send({
        'kind': 'hostResponse',
        'reqId': reqId,
        'error': e.toString(),
      });
    }
  }
}

// ─── Worker entry point + body ─────────────────────────────────────

/// Per-plugin pooled runtime — same model as the old main-isolate
/// pool, just lives in the worker now.
class _PooledRuntime {
  _PooledRuntime({
    required this.runtime,
    required this.pluginId,
    required this.jsCode,
  });

  final JavascriptRuntime runtime;
  final String pluginId;

  /// The exact plugin source this runtime was built from. The pool keys
  /// on `pluginId` and compares this on a hit — a non-cryptographic
  /// `hashCode` could collide and silently reuse the wrong plugin's
  /// compiled runtime, so we compare the full source.
  final String jsCode;

  /// DOM handle registry, scoped to THIS runtime and cleared at the end
  /// of every invocation (see `_handleInvoke`'s finally). Previously a
  /// worker-global map that was never pruned — every parseHtml /
  /// querySelector(All) leaked a full DOM tree (200-500 KB) for the
  /// worker's entire lifetime. Per-invocation clearing is safe because
  /// invocations on one runtime are serialized via [run].
  final Map<int, dynamic> docRegistry = {};
  int _docSeq = 0;
  int nextDocHandle() => ++_docSeq;

  // Per-invocation completers keyed by request id (JS-side).
  final Map<int, ({Completer<dynamic> completer, String method})> pending = {};
  int _reqSeq = 0;
  int nextRequestId() => ++_reqSeq;

  /// Flipped to `true` by the host-bridge callback chains when
  /// `runtime.evaluate(...)` throws (the runtime was disposed mid-flight,
  /// typically because the pool evicted it for a fresher source). The
  /// `_handleInvoke` pump loop checks this and throws fast instead of
  /// busy-waiting until the 60s timeout — without this flag a disposed
  /// runtime would hang every in-flight invocation for the full minute,
  /// then surface a misleading "timed out" error to the user.
  bool disposedMidFlight = false;

  /// Set when this runtime's plugin source changed while it was BUSY.
  ///
  /// Disposing it there would be a self-inflicted [disposedMidFlight] —
  /// and worse in this fork than it looks: `dispose()` nulls the engine,
  /// but the next `evaluate` silently CREATES A NEW ONE rather than
  /// throwing, so the flag never gets set, the invocation's completer
  /// never fires, and the pump loop spins to its 60 s timeout while the
  /// resurrected engine leaks. The window used to be tiny; downloads now
  /// hold runtimes busy for minutes at a time.
  ///
  /// So: drop it from the pool immediately (nothing new is handed it),
  /// and dispose in [run]'s `finally` once the last call finishes.
  bool retired = false;

  Future<void> _previousCall = Future.value();

  /// When this runtime was last handed out. Drives LRU eviction.
  DateTime lastUsed = DateTime.now();

  /// Calls queued or running. A runtime with work outstanding must
  /// never be evicted — disposing it mid-flight is exactly the
  /// [disposedMidFlight] failure, and here it would be self-inflicted.
  int inFlight = 0;

  bool get isBusy => inFlight > 0;

  /// Serializer — only one JS invocation in flight per plugin runtime.
  Future<T> run<T>(Future<T> Function() body) {
    final prior = _previousCall;
    final completer = Completer<T>();
    inFlight++;
    _previousCall = completer.future.then((_) {}, onError: (_) {});
    Future<void>(() async {
      try {
        await prior;
        final result = await body();
        completer.complete(result);
      } catch (e, st) {
        completer.completeError(e, st);
      } finally {
        inFlight--;
        if (retired && inFlight == 0) {
          try {
            runtime.dispose();
          } catch (_) {}
        }
      }
    });
    return completer.future;
  }
}

/// How many plugin runtimes stay resident.
///
/// The pool used to be unbounded — one entry per plugin, evicted only
/// when that plugin's source changed. A global search fans out to EVERY
/// installed source at once, so a user with thirty extensions ended up
/// with thirty live QuickJS runtimes, each holding a JS heap and
/// compiled bytecode, for the rest of the worker's life. One search was
/// enough to get there, and nothing ever gave the memory back.
///
/// Six keeps the sources someone actually reads from warm — re-creating
/// a runtime costs a compile, so evicting too eagerly would make every
/// page load slower — while putting a ceiling on the worst case.
const int kMaxPooledRuntimes = 6;

/// How many runtimes ONE plugin may hold at once.
///
/// [_PooledRuntime.run] serializes per runtime, and it has to: the
/// invocation body clears `docRegistry` in its `finally`, which is only
/// safe because nothing else can be mid-flight on that runtime. So with
/// one runtime per plugin, one source could only ever do one thing at a
/// time — and since a chapter's HTTP request happens INSIDE the JS call,
/// that meant downloads from a source were strictly sequential no matter
/// how many the user queued.
///
/// Three, not more: the global ceiling is [kMaxPooledRuntimes], and a
/// plugin that could claim all six would evict every other source's warm
/// runtime the moment a download started. Three leaves half the pool for
/// whatever the user is browsing while the queue drains.
const int kMaxRuntimesPerPlugin = 3;

/// Makes each pooled runtime's key unique for the life of the worker.
///
/// Slots cannot be keyed by index: eviction leaves holes, and reusing an
/// index would silently hand a caller a runtime that a still-running
/// invocation owns.
int _runtimeSlotSeq = 0;

// Pending host-API call completers (worker-side). Keyed by the
// request id we send to main. (The DOM handle registry is now
// per-runtime — see `_PooledRuntime.docRegistry`.)
final Map<int, Completer<dynamic>> _pendingHostCalls = {};
int _hostCallSeq = 0;

/// Auto-fail a worker→main host call if no response arrives within this
/// window (prevents leaked completers). Set above the worst-case legit
/// Dio request (connect 15s + receive 30s + one ~300ms retry ≈ 45s) so
/// it never races a slow-but-successful fetch.
const Duration _hostCallLivenessTimeout = Duration(seconds: 75);

// The worker's SendPort back to main, set on startup.
SendPort? _toMain;

/// Worker isolate entry. Receives a SendPort to main, sets up its
/// own ReceivePort, sends the port back, then loops on incoming
/// messages.
///
/// The whole body runs inside a [runZonedGuarded] so any uncaught
/// async error (a runtime.evaluate inside a stale completer's
/// then/catchError chain, a JSON encode that throws on a circular
/// value, etc.) surfaces back to main as a `workerWarning` instead of
/// going straight to the Flutter engine's stderr as a noisy
/// `[ERROR:flutter/runtime/dart_isolate.cc] Unhandled exception`.
/// Without this guard the worker's misbehaving futures looked exactly
/// like the app silently crashing on a flaky connection.
void _pluginWorkerEntryPoint(SendPort mainPort) {
  runZonedGuarded(
    () async {
      _toMain = mainPort;
      final receive = ReceivePort();
      mainPort.send({'kind': 'ready', 'port': receive.sendPort});

      final pool = <String, _PooledRuntime>{};

      await for (final raw in receive) {
        if (raw is! Map) continue;
        switch (raw['kind']) {
          case 'invoke':
            // Don't await — let multiple plugins run in parallel
            // (different runtimes). The per-runtime serializer inside
            // `_PooledRuntime.run` prevents same-runtime concurrency.
            unawaited(_handleInvoke(raw, pool, mainPort));
            break;
          case 'hostResponse':
            final reqId = raw['reqId'] as int?;
            if (reqId == null) break;
            final completer = _pendingHostCalls.remove(reqId);
            if (completer == null || completer.isCompleted) break;
            if (raw['error'] != null) {
              completer.completeError(Exception(raw['error'].toString()));
            } else {
              completer.complete(raw['result']);
            }
            break;
          case 'ping':
            // Answered from THIS loop on purpose. A plugin stuck in a
            // synchronous JS loop is blocking the isolate inside an FFI
            // call into QuickJS, so this case never runs and the pong
            // never arrives — which is exactly the signal the main side's
            // watchdog is listening for. A plugin that is merely SLOW is
            // awaiting a host call, the loop is free, and it answers.
            mainPort.send({'kind': 'pong', 'id': raw['id']});
            break;
          case 'shutdown':
            for (final p in pool.values) {
              try {
                p.runtime.dispose();
              } catch (_) {}
            }
            pool.clear();
            receive.close();
            Isolate.exit();
          default:
            // Unknown message kind — ignore rather than silently falling
            // through. Surfacing it to main as an error keeps protocol drift
            // visible instead of hanging a completer somewhere.
            _toMain?.send({
              'kind': 'workerWarning',
              'message': 'Unknown worker message kind: ${raw['kind']}',
            });
        }
      }
    },
    (error, stack) {
      // Any uncaught async error in the worker zone — usually a stale
      // completer's continuation throwing after the originating
      // invocation already finished — gets reported back to main so it
      // surfaces in our usual log surface instead of stderr.
      try {
        mainPort.send({
          'kind': 'workerWarning',
          'message': 'Unhandled in worker: $error',
        });
      } catch (_) {
        // Main port may already be closed at this point — swallow rather
        // than re-throw from the zone's own error handler (which would
        // just print to stderr the same noisy unhandled-exception line
        // we set this guard up to suppress).
      }
    },
  );
}

Future<void> _handleInvoke(
  Map raw,
  Map<String, _PooledRuntime> pool,
  SendPort mainPort,
) async {
  final reqId = raw['reqId'] as int;
  final pluginId = raw['pluginId'] as String;
  final jsCode = raw['jsCode'] as String;
  final method = raw['method'] as String;
  final args = raw['args'] as List<dynamic>;
  final settings = (raw['settings'] as Map).cast<String, String>();

  try {
    final pooled = await _acquireWorkerRuntime(
      pool,
      pluginId: pluginId,
      jsCode: jsCode,
      settings: settings,
    );

    final result = await pooled.run<dynamic>(() async {
      // Refresh `__appSettings` snapshot for this call.
      pooled.runtime.evaluate(
        'globalThis.__appSettings = ${jsonEncode(settings)};',
      );
      final jsReqId = pooled.nextRequestId();
      final completer = Completer<dynamic>();
      pooled.pending[jsReqId] = (completer: completer, method: method);
      try {
        final argsJson = jsonEncode(args);
        pooled.runtime.evaluate(
          '__pluginInvoke(${jsonEncode(method)}, $argsJson, $jsReqId);',
        );
        const timeout = Duration(seconds: 60);
        // A Stopwatch, NOT `DateTime.now()`. Android freezes a
        // backgrounded process, and a wall-clock deadline keeps counting
        // through the freeze — so a download that was perfectly healthy
        // when the user switched apps threw "timed out after 60s" on the
        // very first loop iteration after thawing, however briefly it had
        // actually been running. A Stopwatch measures time this isolate
        // was awake, which is the thing the timeout is actually about.
        final elapsed = Stopwatch()..start();
        while (!completer.isCompleted) {
          // Fail fast if the runtime got disposed mid-flight (the
          // host-bridge callback chain caught a `runtime.evaluate`
          // failure and flipped this flag). Without this check, the
          // pump loop would spin until the 60s deadline and surface a
          // misleading "Plugin invocation timed out" — masking what is
          // actually an immediate disposal.
          if (pooled.disposedMidFlight) {
            throw Exception('Plugin runtime was disposed mid-invocation');
          }
          if (elapsed.elapsed > timeout) {
            throw Exception(
              'Plugin invocation timed out after ${timeout.inSeconds}s',
            );
          }
          // Adaptive pump: when JS made progress (a microtask ran —
          // e.g. a local app.parseHtml DOM op resolved), keep pumping
          // tight (Duration.zero still yields to the event loop so
          // port messages + timers are processed, but adds no latency).
          // When idle (jobs == 0, i.e. we're awaiting a network
          // response from main), back off a touch to avoid busy-spin.
          // This is what makes DOM-heavy cleanup fast in the worker —
          // each querySelector / text / remove resolves on the next
          // tick instead of 5 ms later.
          final jobs = pooled.runtime.executePendingJob();
          await Future<void>.delayed(
            jobs > 0 ? Duration.zero : const Duration(milliseconds: 2),
          );
        }
        return await completer.future;
      } finally {
        pooled.pending.remove(jsReqId);
        // Free this invocation's parsed DOM trees. Safe here (inside the
        // serialized `run` body) — the next invocation on this runtime
        // can't have started yet, and the result is already serialized.
        pooled.docRegistry.clear();
      }
    });

    mainPort.send({
      'kind': 'result',
      'reqId': reqId,
      'pluginId': pluginId,
      'result': jsonEncode(result),
    });
  } catch (e) {
    mainPort.send({
      'kind': 'result',
      'reqId': reqId,
      'pluginId': pluginId,
      'error': e.toString(),
    });
  }
}

/// Disposes least-recently-used runtimes until the pool is back under
/// [kMaxPooledRuntimes], leaving room for the one about to be added.
///
/// Busy runtimes are never candidates: a global search has every source
/// in flight at once, and evicting one of those would dispose a runtime
/// mid-invocation and fail a search the user is watching. If everything
/// is busy the pool is allowed to exceed its bound for the duration —
/// a temporary overshoot is much cheaper than a wrong answer.
void _evictColdRuntimes(Map<String, _PooledRuntime> pool) {
  final doomed = runtimeEvictionCandidates([
    for (final e in pool.entries)
      (key: e.key, lastUsed: e.value.lastUsed, busy: e.value.isBusy),
  ]);
  for (final key in doomed) {
    try {
      pool.remove(key)?.runtime.dispose();
    } catch (_) {}
  }
}

/// One pool entry, as far as the eviction policy is concerned.
typedef PoolEntry = ({String key, DateTime lastUsed, bool busy});

/// Which entries to drop to make room for one more.
///
/// Pure, and separated from the pool it acts on, because the policy is
/// the part worth testing and the thing it acts on is a QuickJS runtime
/// that cannot be constructed in a unit test.
List<String> runtimeEvictionCandidates(List<PoolEntry> entries) {
  if (entries.length < kMaxPooledRuntimes) return const [];
  final idle = entries.where((e) => !e.busy).toList()
    ..sort((a, b) => a.lastUsed.compareTo(b.lastUsed));
  // +1 because the caller is about to add an entry.
  var over = entries.length - kMaxPooledRuntimes + 1;
  final out = <String>[];
  for (final e in idle) {
    if (over <= 0) break;
    out.add(e.key);
    over--;
  }
  return out;
}

Future<_PooledRuntime> _acquireWorkerRuntime(
  Map<String, _PooledRuntime> pool, {
  required String pluginId,
  required String jsCode,
  required Map<String, String> settings,
}) async {
  // A plugin may hold several runtimes — see [kMaxRuntimesPerPlugin].
  // The FULL source is compared rather than a hash: a `jsCode.hashCode`
  // key could collide and silently reuse the wrong compiled runtime.
  var slots = [
    for (final e in pool.entries)
      if (e.value.pluginId == pluginId) e,
  ];

  // A source change invalidates EVERY slot at once — they were all
  // compiled from bytes that are no longer installed. Disposing only
  // the one we happened to look at would leave the rest running the old
  // build, which is the stale-code bug this comparison exists to stop.
  //
  // EVERY slot is checked, not just the first: a caller that read
  // `plugin.jsCode` before an update landed can arrive with stale source
  // while newer slots are live, and disposing those would ping-pong the
  // pool between two builds.
  final stale = [
    for (final e in slots)
      if (e.value.jsCode != jsCode) e,
  ];
  if (stale.isNotEmpty) {
    for (final e in stale) {
      pool.remove(e.key);
      if (e.value.isBusy) {
        // In flight — see [_PooledRuntime.retired].
        e.value.retired = true;
      } else {
        try {
          e.value.runtime.dispose();
        } catch (_) {}
      }
    }
    slots = [
      for (final e in slots)
        if (e.value.jsCode == jsCode) e,
    ];
  }

  // An IDLE slot first — that is the entire point of having more than
  // one. `run` queues behind whatever a busy runtime is doing, and a
  // plugin holds its runtime for the whole chapter fetch.
  for (final e in slots) {
    if (!e.value.isBusy) {
      e.value.lastUsed = DateTime.now();
      return e.value;
    }
  }

  // All busy and at a ceiling: queue behind the least loaded rather than
  // growing without bound.
  //
  // TWO ceilings, and the global one matters. `kMaxRuntimesPerPlugin`
  // alone would let `parallelSourceLimit` sources x 3 runtimes sit busy
  // — up to 15 against a pool meant to hold 6 — because eviction quite
  // correctly refuses to touch a busy runtime, so the pool would simply
  // overshoot. An EXTRA slot for a plugin is an optimisation, not a
  // requirement: when the pool is full of runtimes that cannot be
  // evicted, take the slot we already have instead of growing.
  final poolIsFull =
      pool.length >= kMaxPooledRuntimes &&
      runtimeEvictionCandidates([
        for (final e in pool.entries)
          (key: e.key, lastUsed: e.value.lastUsed, busy: e.value.isBusy),
      ]).isEmpty;
  if (slots.isNotEmpty &&
      (slots.length >= kMaxRuntimesPerPlugin || poolIsFull)) {
    final least = slots.reduce(
      (a, b) => a.value.inFlight <= b.value.inFlight ? a : b,
    );
    least.value.lastUsed = DateTime.now();
    return least.value;
  }

  _evictColdRuntimes(pool);

  final runtime = newPluginJsRuntime();
  final pooled = _PooledRuntime(
    runtime: runtime,
    pluginId: pluginId,
    jsCode: jsCode,
  );

  // ─── Wire up host API ───
  // `app.request` proxies to main via SendPort.
  runtime.onMessage('AppRequest', (args) {
    final map = args is Map ? args : const <String, dynamic>{};
    final jsId = (map['id'] as String?) ?? '';
    final url = (map['url'] as String?) ?? '';
    final opts = (map['opts'] as Map?)?.cast<String, dynamic>() ?? const {};
    final reqId = ++_hostCallSeq;
    final completer = Completer<dynamic>();
    _pendingHostCalls[reqId] = completer;
    // Liveness timeout: if main never delivers a `hostResponse` (e.g.
    // it crashed mid-fetch, or `dispose()` killed the bridge), this
    // completer would stay alive in `_pendingHostCalls` forever and
    // accumulate over long sessions. Auto-fail after
    // [_hostCallLivenessTimeout] — set comfortably ABOVE the worst-case
    // legit Dio request (connect 15s + receive 30s + one 300ms retry) so
    // a genuinely-slow-but-successful fetch resolves through the normal
    // path and never races the timer (the previous 30s EQUALLED Dio's
    // receiveTimeout, so a ~30s success could lose the race). Cancelled
    // when the hostResponse arrives.
    final livenessTimer = Timer(_hostCallLivenessTimeout, () {
      if (_pendingHostCalls.remove(reqId) != null && !completer.isCompleted) {
        completer.completeError(
          Exception('Host call $reqId (app.request) timed out'),
        );
      }
    });
    _toMain?.send({
      'kind': 'hostRequest',
      'reqId': reqId,
      'pluginId': pluginId,
      'method': 'request',
      'args': {'url': url, 'opts': opts},
    });
    completer.future
        .then((body) {
          livenessTimer.cancel();
          // If the runtime got disposed mid-flight (pool eviction on a
          // plugin code change), `evaluate` throws. Catch it AND flip the
          // pooled `disposedMidFlight` flag so `_handleInvoke`'s pump
          // loop fails the parent invocation fast — otherwise the JS
          // Promise we were bridging just never settles and the pump
          // busy-waits until the 60s timeout.
          try {
            runtime.evaluate(
              '__appReqResolve(${jsonEncode(jsId)}, ${jsonEncode(body ?? '')});',
            );
          } catch (_) {
            pooled.disposedMidFlight = true;
          }
        })
        .catchError((e) {
          livenessTimer.cancel();
          try {
            runtime.evaluate(
              '__appReqReject(${jsonEncode(jsId)}, ${jsonEncode(e.toString())});',
            );
          } catch (_) {
            pooled.disposedMidFlight = true;
          }
        });
  });

  // `app.parseHtml` runs locally — package:html is pure Dart. Handles
  // live in THIS runtime's `docRegistry` (cleared each invocation).
  runtime.onMessage('AppParseHtml', (args) {
    final map = args is Map ? args : const <String, dynamic>{};
    final action = map['action'] as String?;
    if (action == 'parse') {
      final html = (map['html'] as String?) ?? '';
      final id = (map['id'] as String?) ?? '';
      final handle = pooled.nextDocHandle();
      pooled.docRegistry[handle] = html_parser.parse(html);
      runtime.evaluate('__parseHtmlResolve(${jsonEncode(id)}, $handle);');
      return;
    }
    // For DOM operations we route through a unified handler that
    // matches the main-isolate `app_parse_html.dart` protocol.
    final replyId = (map['id'] as String?) ?? '';
    final handle = (map['handle'] as int?) ?? 0;
    final node = pooled.docRegistry[handle];
    try {
      final result = _runDomOp(map, node, pooled);
      runtime.evaluate(
        '__parseHtmlResolve(${jsonEncode(replyId)}, ${jsonEncode(result)});',
      );
    } catch (e) {
      runtime.evaluate(
        '__parseHtmlReject(${jsonEncode(replyId)}, ${jsonEncode(e.toString())});',
      );
    }
  });

  // `app.utils` is pure JS, no channel needed.

  // `app.settings.set` proxies to main; `app.settings.get` reads from
  // the snapshot we set on `globalThis.__appSettings`.
  runtime.onMessage('AppSettingsSet', (args) {
    final map = args is Map ? args : const <String, dynamic>{};
    final jsId = (map['id'] as String?) ?? '';
    final key = (map['key'] as String?) ?? '';
    final value = (map['value'] as String?) ?? '';
    final reqId = ++_hostCallSeq;
    final completer = Completer<dynamic>();
    _pendingHostCalls[reqId] = completer;
    // Same liveness timeout as AppRequest — see that block for the
    // rationale (avoids leaked completers in long sessions).
    final livenessTimer = Timer(_hostCallLivenessTimeout, () {
      if (_pendingHostCalls.remove(reqId) != null && !completer.isCompleted) {
        completer.completeError(
          Exception('Host call $reqId (app.settings.set) timed out'),
        );
      }
    });
    _toMain?.send({
      'kind': 'hostRequest',
      'reqId': reqId,
      'pluginId': pluginId,
      'method': 'settings.set',
      'args': {'key': key, 'value': value},
    });
    completer.future
        .then((_) {
          livenessTimer.cancel();
          // Same disposed-runtime guard as the AppRequest path above —
          // flip the pooled flag so the pump loop fails fast.
          try {
            // Reflect the write into the in-memory snapshot too.
            runtime.evaluate(
              'globalThis.__appSettings[${jsonEncode(key)}] = ${jsonEncode(value)};',
            );
            runtime.evaluate(
              '__appSettingsResolve(${jsonEncode(jsId)}, true, null);',
            );
          } catch (_) {
            pooled.disposedMidFlight = true;
          }
        })
        .catchError((e) {
          livenessTimer.cancel();
          try {
            runtime.evaluate(
              '__appSettingsResolve(${jsonEncode(jsId)}, false, ${jsonEncode(e.toString())});',
            );
          } catch (_) {
            pooled.disposedMidFlight = true;
          }
        });
  });

  // ─── Evaluate host-API bootstrap JS + plugin code ───
  // The bootstrap JS literals are duplicated from the main-isolate
  // host_api/*.dart files. We keep them here in raw strings to avoid
  // a dependency on those files from the worker isolate (they import
  // dio/etc and we don't want main-isolate-only imports leaking in).
  runtime.evaluate(_appRequestBootstrap);
  runtime.evaluate(_appParseHtmlBootstrap);
  runtime.evaluate(_appUtilsBootstrap);
  runtime.evaluate(_appSettingsBootstrap);
  runtime.evaluate('globalThis.__appSettings = ${jsonEncode(settings)};');
  runtime.evaluate('globalThis.module = { exports: {} };');
  final evalResult = runtime.evaluate(jsCode);
  if (evalResult.isError) {
    runtime.dispose();
    throw Exception('Plugin source failed to load: ${evalResult.stringResult}');
  }
  runtime.evaluate(_invokerJs);

  // Channel back from JS when an invocation completes.
  runtime.onMessage('__PluginResult', (args) {
    final map = args is Map ? args : const <String, dynamic>{};
    final id = map['id'];
    if (id is! int) return;
    final entry = pooled.pending[id];
    if (entry == null || entry.completer.isCompleted) return;
    if (map.containsKey('ok')) {
      try {
        entry.completer.complete(jsonDecode(map['ok'] as String));
      } on FormatException catch (e) {
        entry.completer.completeError(
          Exception('Plugin returned non-JSON: ${e.message}'),
        );
      }
    } else {
      entry.completer.completeError(
        Exception(map['err']?.toString() ?? 'Unknown plugin error'),
      );
    }
  });

  pool['$pluginId#${++_runtimeSlotSeq}'] = pooled;
  return pooled;
}

/// DOM operations — mirrors the main-isolate `app_parse_html.dart`
/// case-based dispatch. Kept in the worker so DOM queries don't
/// bounce back to main.
dynamic _runDomOp(Map map, dynamic node, _PooledRuntime pooled) {
  if (node == null) {
    throw Exception('Unknown DOM handle');
  }
  final op = map['op'] as String?;
  switch (op) {
    case 'text':
      // Optional `exclude` CSS selector — strip matching descendants
      // BEFORE reading text. We clone the node first so the removal is
      // NOT destructive: a plugin can call `.text({exclude})` and then
      // still read `.html()` / `.text()` on the same handle and see the
      // original DOM. (One host round-trip regardless of how many nodes
      // are excluded — the fix for the chapter-list-in-synopsis freeze.)
      final exclude = map['exclude'] as String?;
      if (node is dom.Element && exclude != null && exclude.isNotEmpty) {
        final scratch = node.clone(true);
        for (final el in scratch.querySelectorAll(exclude)) {
          el.remove();
        }
        return scratch.text;
      }
      if (node is dom.Document) return node.body?.text ?? '';
      if (node is dom.Element) return node.text;
      return '';
    case 'html':
      if (node is dom.Document) return node.body?.innerHtml ?? '';
      if (node is dom.Element) return node.innerHtml;
      return '';
    case 'attr':
      final attr = (map['attr'] as String?) ?? '';
      if (node is dom.Element) return node.attributes[attr];
      return null;
    case 'querySelector':
      final sel = (map['selector'] as String?) ?? '';
      final found = node is dom.Document
          ? node.querySelector(sel)
          : (node is dom.Element ? node.querySelector(sel) : null);
      if (found == null) return null;
      final handle = pooled.nextDocHandle();
      pooled.docRegistry[handle] = found;
      return handle;
    case 'querySelectorAll':
      final sel = (map['selector'] as String?) ?? '';
      final list = node is dom.Document
          ? node.querySelectorAll(sel)
          : (node is dom.Element
                ? node.querySelectorAll(sel)
                : <dom.Element>[]);
      final handles = <int>[];
      for (final el in list) {
        final h = pooled.nextDocHandle();
        pooled.docRegistry[h] = el;
        handles.add(h);
      }
      return handles;
    case 'remove':
      // Detach the element from its parent (cheerio `.remove()`
      // parity). No-op on a Document or an already-detached node.
      if (node is dom.Element) node.remove();
      return null;
    default:
      throw Exception('Unknown DOM op: $op');
  }
}

// ─── JS bootstraps (mirrored from main-isolate host_api/*.dart) ───
//
// These string constants are intentional duplicates of the bootstrap
// JS in `app_request.dart`, `app_parse_html.dart`, `app_utils.dart`,
// and `app_settings.dart`. The worker can't easily import those files
// because they pull in dio/drift/Riverpod (main-isolate-only). Keep
// the bootstraps in sync if you edit the originals.

const String _appRequestBootstrap = r'''
(function () {
  var __reqId = 0;
  var __reqCallbacks = {};
  if (typeof globalThis.app === 'undefined') globalThis.app = {};
  globalThis.app.request = function (url, opts) {
    return new Promise(function (resolve, reject) {
      __reqId += 1;
      var id = '' + __reqId;
      __reqCallbacks[id] = { resolve: resolve, reject: reject };
      sendMessage('AppRequest', JSON.stringify({ id: id, url: url, opts: opts || {} }));
    });
  };
  globalThis.__appReqResolve = function (id, body) {
    var cb = __reqCallbacks[id];
    if (cb) { delete __reqCallbacks[id]; cb.resolve(body); }
  };
  globalThis.__appReqReject = function (id, error) {
    var cb = __reqCallbacks[id];
    if (cb) { delete __reqCallbacks[id]; cb.reject(new Error(error)); }
  };
})();
''';

const String _appParseHtmlBootstrap = r'''
(function () {
  var __phId = 0;
  var __phCallbacks = {};
  if (typeof globalThis.app === 'undefined') globalThis.app = {};
  function send(payload) {
    return new Promise(function (resolve, reject) {
      __phId += 1;
      var id = '' + __phId;
      __phCallbacks[id] = { resolve: resolve, reject: reject };
      payload.id = id;
      sendMessage('AppParseHtml', JSON.stringify(payload));
    });
  }
  function makeNode(handle) {
    return {
      _handle: handle,
      text: function (opts) { return send({ action: 'op', op: 'text', handle: handle, exclude: (opts && opts.exclude) || null }); },
      html: function () { return send({ action: 'op', op: 'html', handle: handle }); },
      attr: function (name) { return send({ action: 'op', op: 'attr', handle: handle, attr: name }); },
      querySelector: function (sel) {
        return send({ action: 'op', op: 'querySelector', handle: handle, selector: sel })
          .then(function (h) { return h == null ? null : makeNode(h); });
      },
      querySelectorAll: function (sel) {
        return send({ action: 'op', op: 'querySelectorAll', handle: handle, selector: sel })
          .then(function (handles) { return handles.map(makeNode); });
      },
      remove: function () {
        return send({ action: 'op', op: 'remove', handle: handle });
      }
    };
  }
  globalThis.app.parseHtml = function (html) {
    return send({ action: 'parse', html: html }).then(makeNode);
  };
  globalThis.__parseHtmlResolve = function (id, value) {
    var cb = __phCallbacks[id];
    if (cb) { delete __phCallbacks[id]; cb.resolve(value); }
  };
  globalThis.__parseHtmlReject = function (id, error) {
    var cb = __phCallbacks[id];
    if (cb) { delete __phCallbacks[id]; cb.reject(new Error(error)); }
  };
})();
''';

const String _appUtilsBootstrap = r'''
(function () {
  if (typeof globalThis.app === 'undefined') globalThis.app = {};
  if (typeof globalThis.app.utils === 'undefined') globalThis.app.utils = {};
  globalThis.app.utils.cleanText = function (s) {
    if (s == null) return '';
    return String(s).trim().replace(/\s+/g, ' ');
  };
  globalThis.app.utils.absoluteUrl = function (base, rel) {
    if (rel == null || rel === '') return base == null ? '' : String(base);
    rel = String(rel);
    if (base == null || base === '') return rel;
    base = String(base);
    if (/^https?:\/\//i.test(rel)) return rel;
    if (/^\/\//.test(rel)) {
      var pm = base.match(/^(https?:)/i);
      return (pm ? pm[1] : 'https:') + rel;
    }
    if (rel.charAt(0) === '/') {
      var om = base.match(/^(https?:\/\/[^\/]+)/i);
      return (om ? om[1] : base.replace(/\/[^\/]*$/, '')) + rel;
    }
    // Path-relative — split origin + path first (see app_utils.dart).
    var m = base.match(/^(https?:\/\/[^\/]+)(\/[^?#]*)?/i);
    var origin = m ? m[1] : '';
    var path = (m && m[2]) ? m[2] : '/';
    path = path.replace(/\/[^\/]*$/, '/');
    var parts = (path + rel).split('/');
    var out = [];
    for (var i = 0; i < parts.length; i++) {
      if (parts[i] === '..') {
        if (out.length > 1 && out[out.length - 1] !== '') out.pop();
      } else if (parts[i] !== '.') {
        out.push(parts[i]);
      }
    }
    return origin + out.join('/');
  };
  globalThis.app.utils.parseDate = function (input) {
    if (input == null || input === '') return null;
    var d;
    if (typeof input === 'number') {
      d = new Date(input < 1e11 ? input * 1000 : input);
    } else {
      d = new Date(String(input));
    }
    if (isNaN(d.getTime())) return null;
    return d.toISOString();
  };
})();
''';

const String _appSettingsBootstrap = r'''
(function () {
  var __sId = 0;
  var __sCallbacks = {};
  if (typeof globalThis.app === 'undefined') globalThis.app = {};
  if (typeof globalThis.app.settings === 'undefined') globalThis.app.settings = {};
  if (typeof globalThis.__appSettings === 'undefined') globalThis.__appSettings = {};
  globalThis.app.settings.get = function (key) {
    if (Object.prototype.hasOwnProperty.call(globalThis.__appSettings, key)) {
      return globalThis.__appSettings[key];
    }
    return null;
  };
  globalThis.app.settings.set = function (key, value) {
    return new Promise(function (resolve, reject) {
      __sId += 1;
      var id = '' + __sId;
      __sCallbacks[id] = { resolve: resolve, reject: reject };
      sendMessage('AppSettingsSet', JSON.stringify({ id: id, key: key, value: String(value) }));
    });
  };
  globalThis.__appSettingsResolve = function (id, ok, err) {
    var cb = __sCallbacks[id];
    if (cb) {
      delete __sCallbacks[id];
      if (ok) cb.resolve(); else cb.reject(new Error(err || 'settings.set failed'));
    }
  };
})();
''';

/// Invoker JS — same as the main-isolate version. Drives plugin
/// method calls + result reporting via the `__PluginResult` channel.
const String _invokerJs = r'''
globalThis.__pluginInvoke = function (method, args, reqId) {
  var src = globalThis.module && globalThis.module.exports;
  if (!src || (typeof src !== 'object' && typeof src !== 'function')) {
    sendMessage('__PluginResult', JSON.stringify({ id: reqId, err: 'Plugin did not set module.exports' }));
    return;
  }
  var fn = src[method];
  if (typeof fn !== 'function') {
    sendMessage('__PluginResult', JSON.stringify({ id: reqId, err: 'Plugin method not found: ' + method }));
    return;
  }
  Promise.resolve()
    .then(function () { return fn.apply(src, args); })
    .then(function (result) {
      sendMessage('__PluginResult', JSON.stringify({ id: reqId, ok: JSON.stringify(result) }));
    }, function (err) {
      var msg = (err && err.message) ? err.message : String(err);
      sendMessage('__PluginResult', JSON.stringify({ id: reqId, err: msg }));
    });
};
''';
