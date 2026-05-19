// PluginService — invokes plugin methods. Each call:
//   1. Loads the plugin's jsCode from the DB
//   2. Creates a fresh JsRuntime
//   3. Installs the `app.*` host API (request / parseHtml / utils)
//   4. Polyfills `module.exports = {}` so plugin code can register
//   5. Evaluates the plugin source
//   6. Calls the requested method with args and JSON-stringifies the result
//   7. Disposes the runtime
//
// Per-invocation runtimes are deliberate (ARCHITECTURE.md §5):
// stateless calls, no leakage between invocations, plugins cannot retain
// stateful caches.

import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';

import '../database/database.dart';
import '../js_engine/host_api/host_api.dart';
import '../js_engine/js_runtime.dart';
import 'plugin_settings_schema.dart';
import 'plugin_settings_service.dart';

/// Thrown for any plugin invocation failure — bad source, bad method,
/// schema mismatch in the result, plugin disabled / not installed.
class PluginException implements Exception {
  PluginException({required this.pluginId, required this.message});

  final String pluginId;
  final String message;

  @override
  String toString() => 'PluginException($pluginId): $message';
}

/// Public invocation API. The rest of the app (Browse, Search, Library
/// auto-update, etc.) talks to plugins exclusively through this class.
class PluginService {
  PluginService({
    required AppDatabase db,
    required Dio dio,
    required PluginSettingsService settingsService,
  }) : _db = db,
       _dio = dio,
       _settingsService = settingsService;

  final AppDatabase _db;
  final Dio _dio;
  final PluginSettingsService _settingsService;

  // ─── Public method shims (per ARCHITECTURE.md §20.4) ───────────────

  /// Returns: `[{url, title, coverUrl}, ...]`
  Future<List<Map<String, dynamic>>> getPopular(
    String pluginId,
    int page,
  ) async {
    final result = await _invoke(pluginId, 'getPopular', [page]);
    return _asListOfMaps(pluginId, 'getPopular', result);
  }

  /// Returns: `[{url, title, coverUrl}, ...]`
  Future<List<Map<String, dynamic>>> getLatest(
    String pluginId,
    int page,
  ) async {
    final result = await _invoke(pluginId, 'getLatest', [page]);
    return _asListOfMaps(pluginId, 'getLatest', result);
  }

  /// Returns: `[{url, title, coverUrl}, ...]`
  Future<List<Map<String, dynamic>>> search(
    String pluginId,
    String query,
    int page,
  ) async {
    final result = await _invoke(pluginId, 'search', [query, page]);
    return _asListOfMaps(pluginId, 'search', result);
  }

  /// Returns: `{title, author, description, coverUrl, status, genres,
  /// chapters: [{url, name, chapterNumber, dateUpload?}, ...]}`
  Future<Map<String, dynamic>> getNovelDetails(
    String pluginId,
    String novelUrl,
  ) async {
    final result = await _invoke(pluginId, 'getNovelDetails', [novelUrl]);
    return _asMap(pluginId, 'getNovelDetails', result);
  }

  /// Returns: `{paragraphs: [...]}` or `{text: '...'}`
  Future<Map<String, dynamic>> getChapter(
    String pluginId,
    String chapterUrl,
  ) async {
    final result = await _invoke(pluginId, 'getChapter', [chapterUrl]);
    return _asMap(pluginId, 'getChapter', result);
  }

  // ─── Engine ─────────────────────────────────────────────────────────

  Future<dynamic> _invoke(
    String pluginId,
    String method,
    List<dynamic> args,
  ) async {
    final plugin =
        await (_db.select(_db.plugins)
              ..where((t) => t.id.equals(pluginId))
              ..limit(1))
            .getSingleOrNull();

    if (plugin == null) {
      throw PluginException(
        pluginId: pluginId,
        message: 'Plugin not installed',
      );
    }
    if (!plugin.enabled) {
      throw PluginException(pluginId: pluginId, message: 'Plugin is disabled');
    }

    // Per-plugin settings (ARCHITECTURE.md §22) — layer the user's
    // persisted values on top of the schema defaults so `app.settings.get`
    // returns a meaningful value even on first run. Schema extraction
    // is a separate JS evaluation pass because the plugin's `settings`
    // array must be readable BEFORE we set up the real runtime — we
    // need the defaults to feed into `setupAppSettings`.
    final schema = await extractSettingsSchema(plugin.jsCode);
    final persisted = await _settingsService.getMany(pluginId);
    final merged = <String, String>{
      for (final entry in schema) entry.key: entry.defaultValue,
      ...persisted,
    };

    final runtime = JsRuntime();
    try {
      await setupHostApi(runtime, dio: _dio, pluginId: pluginId);
      await setupAppSettings(
        runtime,
        pluginId: pluginId,
        service: _settingsService,
        initialSettings: merged,
      );

      // Polyfill `module.exports` — plugin code uses `module.exports = {...}`
      // to register itself (Node.js / Tachiyomi convention).
      await runtime.evaluateOrThrow('globalThis.module = { exports: {} };');

      // Evaluate the plugin source itself.
      try {
        await runtime.evaluateOrThrow(plugin.jsCode);
      } on JsException catch (e) {
        throw PluginException(
          pluginId: pluginId,
          message: 'Plugin source failed to load: ${e.message}',
        );
      }

      // Inject the invoker JS — sendMessage-based completion. The
      // tachibana-shin fork's `evaluateAsync` doesn't actually resolve
      // Promises (it's just `Future.value(evaluate(...))`), so we drive
      // completion via sendMessage + a manual event-loop pump below.
      await runtime.evaluateOrThrow(_invokerJs);

      // Channel the invoker calls when the plugin method resolves /
      // rejects. Drives completion of [_invoke].
      final completer = Completer<dynamic>();
      runtime.registerChannel('__PluginResult', (args) {
        if (completer.isCompleted) return;
        final map = args is Map ? args : const <String, dynamic>{};
        if (map.containsKey('ok')) {
          try {
            completer.complete(jsonDecode(map['ok'] as String));
          } on FormatException catch (e) {
            completer.completeError(
              PluginException(
                pluginId: pluginId,
                message:
                    'Plugin returned non-JSON for "$method": ${e.message} '
                    '(payload was: ${_truncate(map['ok'] as String)})',
              ),
            );
          }
        } else {
          completer.completeError(
            PluginException(
              pluginId: pluginId,
              message: map['err']?.toString() ?? 'Unknown plugin error',
            ),
          );
        }
      });

      // Trigger the work synchronously. The invoker schedules
      // `Promise.resolve().then(...)` — pumped via executePendingJob below.
      final argsJson = jsonEncode(args);
      runtime.evaluate('__pluginInvoke(${jsonEncode(method)}, $argsJson);');

      // Pump until the channel callback completes the completer (or
      // we hit the 30 s timeout).
      const timeout = Duration(seconds: 30);
      final deadline = DateTime.now().add(timeout);
      while (!completer.isCompleted) {
        if (DateTime.now().isAfter(deadline)) {
          throw PluginException(
            pluginId: pluginId,
            message: 'Plugin invocation timed out after ${timeout.inSeconds}s',
          );
        }
        runtime.executePendingJob();
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
      return await completer.future;
    } finally {
      runtime.dispose();
    }
  }

  // ─── Result-shape guards ────────────────────────────────────────────

  Map<String, dynamic> _asMap(String pluginId, String method, dynamic raw) {
    if (raw is! Map) {
      throw PluginException(
        pluginId: pluginId,
        message: '"$method" expected an object, got ${raw.runtimeType}',
      );
    }
    return Map<String, dynamic>.from(raw);
  }

  List<Map<String, dynamic>> _asListOfMaps(
    String pluginId,
    String method,
    dynamic raw,
  ) {
    if (raw is! List) {
      throw PluginException(
        pluginId: pluginId,
        message: '"$method" expected an array, got ${raw.runtimeType}',
      );
    }
    return raw
        .map(
          (e) => e is Map
              ? Map<String, dynamic>.from(e)
              : throw PluginException(
                  pluginId: pluginId,
                  message: '"$method" array item is not an object',
                ),
        )
        .toList();
  }

  String _truncate(String s, [int max = 200]) =>
      s.length <= max ? s : '${s.substring(0, max)}…';
}

const String _invokerJs = r'''
globalThis.__pluginInvoke = function (method, args) {
  var src = globalThis.module && globalThis.module.exports;
  if (!src || (typeof src !== 'object' && typeof src !== 'function')) {
    sendMessage('__PluginResult', JSON.stringify({
      err: 'Plugin did not set module.exports'
    }));
    return;
  }
  var fn = src[method];
  if (typeof fn !== 'function') {
    sendMessage('__PluginResult', JSON.stringify({
      err: 'Plugin method not found: ' + method
    }));
    return;
  }
  Promise.resolve()
    .then(function () { return fn.apply(src, args); })
    .then(function (result) {
      sendMessage('__PluginResult', JSON.stringify({
        ok: JSON.stringify(result)
      }));
    }, function (err) {
      var msg = (err && err.message) ? err.message : String(err);
      sendMessage('__PluginResult', JSON.stringify({ err: msg }));
    });
};
''';
