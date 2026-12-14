// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// PluginService — invokes plugin methods. Each call:
//   1. Loads the plugin's jsCode from the DB
//   2. Creates a fresh JsRuntime
//   3. Installs the `app.*` host API (request / parseHtml / utils)
//   4. Polyfills `module.exports = {}` so plugin code can register
//   5. Evaluates the plugin source
//   6. Calls the requested method with args and JSON-stringifies the result
//   7. Disposes the runtime
//
// Per-invocation runtimes are deliberate:
// stateless calls, no leakage between invocations, plugins cannot retain
// stateful caches.

import 'dart:async';

import 'package:dio/dio.dart';

import '../database/database.dart';
import '../settings/app_settings_service.dart';
import 'plugin_base_url.dart';
import 'plugin_filters_schema.dart';
import 'plugin_settings_schema.dart';
import 'plugin_settings_service.dart';
import 'plugin_trust_service.dart';
import 'plugin_worker.dart';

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
///
/// As of the off-isolate refactor, every `_invoke` ships the work to
/// a long-lived [PluginWorker] isolate. The main isolate only handles:
///   - DB reads for plugin metadata + persisted settings
///   - Host-API bridges (Dio fetches, settings writes) on demand
/// Thrown instead of performing a source fetch while downloaded-only
/// mode is on. A distinct type (not a `PluginException`) so the UI can
/// say "this is a setting you chose" rather than "the source failed" —
/// blaming the source for a deliberate user setting is the kind of
/// error message that generates bug reports.
class DownloadedOnlyModeException implements Exception {
  const DownloadedOnlyModeException();

  @override
  String toString() =>
      'DownloadedOnlyModeException: downloaded-only mode is on';
}

class PluginService {
  PluginService({
    required AppDatabase db,
    required Dio dio,
    required PluginSettingsService settingsService,
  }) : _db = db,
       _dio = dio,
       _settingsService = settingsService,
       _worker = PluginWorker(dio: dio, settings: settingsService);

  final AppDatabase _db;
  late final PluginTrustService _trust = PluginTrustService(_db);
  // Kept for parity with the previous constructor — used now only as
  // the source of truth handed to the worker. Direct Dio usage moved
  // off main as part of the off-isolate refactor.
  // ignore: unused_field
  final Dio _dio;
  final PluginSettingsService _settingsService;
  final PluginWorker _worker;

  /// Tears down the worker isolate. Call from app shutdown.
  void dispose() => _worker.dispose();

  /// In-memory cache of the static settings schema per plugin. Filled
  /// on the first `_invoke` that needs it; subsequent invocations reuse
  /// it. Keyed by pluginId and tagged with the exact `jsCode` it was
  /// extracted from — re-installing with new code misses the cache and
  /// re-extracts. (We compare the full source rather than a `hashCode`
  /// to avoid a collision silently returning a stale schema.)
  ///
  /// Schema extraction still runs on the main isolate (it spawns a
  /// throwaway runtime), but only once per plugin per session.
  final Map<String, ({String jsCode, List<SettingSchema> schema})>
  _schemaCache = {};

  /// Same caching scheme as [_schemaCache] but for the source's search
  /// filter schema. See [getFilters].
  final Map<String, ({String jsCode, List<FilterSchema> filters})>
  _filtersCache = {};

  /// Tears down the worker isolate. Compatibility shim for callers
  /// expecting the pre-worker API.
  void disposePool() => _worker.dispose();

  // ─── Public method shims ───────────────

  /// Returns: `[{url, title, coverUrl}, ...]`. [filters] (from the
  /// source's declared filter schema) is passed as a trailing argument
  /// when present; plugins without filters ignore it.
  Future<List<Map<String, dynamic>>> getPopular(
    String pluginId,
    int page, {
    Map<String, dynamic>? filters,
  }) async {
    final List<dynamic> args = filters == null ? [page] : [page, filters];
    final result = await _invoke(pluginId, 'getPopular', args);
    return _asListOfMaps(pluginId, 'getPopular', result);
  }

  /// Returns: `[{url, title, coverUrl}, ...]`
  Future<List<Map<String, dynamic>>> getLatest(
    String pluginId,
    int page, {
    Map<String, dynamic>? filters,
  }) async {
    final List<dynamic> args = filters == null ? [page] : [page, filters];
    final result = await _invoke(pluginId, 'getLatest', args);
    return _asListOfMaps(pluginId, 'getLatest', result);
  }

  /// Returns: `[{url, title, coverUrl}, ...]`
  Future<List<Map<String, dynamic>>> search(
    String pluginId,
    String query,
    int page, {
    Map<String, dynamic>? filters,
  }) async {
    final List<dynamic> args = filters == null
        ? [query, page]
        : [query, page, filters];
    final result = await _invoke(pluginId, 'search', args);
    return _asListOfMaps(pluginId, 'search', result);
  }

  /// The source's declared search-filter schema (`module.exports.filters`),
  /// extracted once per plugin per session (cached, keyed by jsCode).
  /// Empty when the plugin declares none. Drives the Source Detail
  /// "Filter" tab.
  Future<List<FilterSchema>> getFilters(String pluginId) async {
    final plugin =
        await (_db.select(_db.plugins)
              ..where((t) => t.id.equals(pluginId))
              ..limit(1))
            .getSingleOrNull();
    if (plugin == null) return const [];
    final cached = _filtersCache[pluginId];
    if (cached != null && cached.jsCode == plugin.jsCode) return cached.filters;
    final filters = plugin.jsCode.contains('filters')
        ? await extractFiltersSchema(plugin.jsCode)
        : const <FilterSchema>[];
    _filtersCache[pluginId] = (jsCode: plugin.jsCode, filters: filters);
    return filters;
  }

  /// The source's `baseUrl` (its site root). Powers the global "Open in
  /// WebView / sign in" action so the user can authenticate on the real
  /// site. Read from the source text, or by running the plugin in the
  /// sandbox when the text does not say (`resolveBaseUrl`); null only
  /// when the plugin exports no http(s) URL at all.
  Future<String?> getBaseUrl(String pluginId) async {
    final plugin =
        await (_db.select(_db.plugins)
              ..where((t) => t.id.equals(pluginId))
              ..limit(1))
            .getSingleOrNull();
    if (plugin == null) return null;
    return resolveBaseUrl(plugin.jsCode);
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

  /// Pre-spins the worker's pooled runtime for [pluginId] + parses the
  /// plugin source WITHOUT making a network call, so the user's first
  /// real tap (getPopular / getNovelDetails) finds a hot runtime.
  ///
  /// IMPORTANT: we pass the plugin's ACTUAL jsCode so the warmed
  /// runtime is keyed the same as the real call (`pluginId:jsCodeHash`)
  /// and gets reused — not a throwaway empty runtime that the first
  /// real call would then dispose + re-create. The `__warmup__` method
  /// doesn't exist on the plugin, so the invoke resolves to a
  /// "method not found" error (caught here) AFTER the runtime is built
  /// + the source parsed — exactly the cold-start work we want done
  /// ahead of time, with zero network traffic.
  Future<void> warmUp(String pluginId) async {
    try {
      final plugin =
          await (_db.select(_db.plugins)
                ..where((t) => t.id.equals(pluginId))
                ..limit(1))
              .getSingleOrNull();
      if (plugin == null || !plugin.enabled) return;
      await _worker.invoke(
        pluginId: pluginId,
        jsCode: plugin.jsCode,
        method: '__warmup__',
        args: const [],
        settings: const {},
      );
    } catch (_) {
      // Warmup is best-effort. Real invocations surface errors.
    }
  }

  // ─── Engine ─────────────────────────────────────────────────────────

  /// Looks up the plugin row + settings on the main isolate, then
  /// ships the actual JS work to the [PluginWorker] isolate.
  /// Read fresh per call rather than cached: the user can flip the
  /// switch while a screen is open, and the next fetch should respect
  /// it. A settings read failing must not block fetching, so the safe
  /// default is "not restricted".
  Future<bool> _downloadedOnlyModeOn() async {
    try {
      return await AppSettingsService(_db).getDownloadedOnlyMode();
    } catch (_) {
      return false;
    }
  }

  Future<dynamic> _invoke(
    String pluginId,
    String method,
    List<dynamic> args,
  ) async {
    // Downloaded-only mode is enforced HERE rather than at each call
    // site because this is the single chokepoint every plugin method
    // passes through — so no future feature can accidentally reach the
    // network behind the user's back. Reading from disk is unaffected:
    // the reader tries a downloaded file before it ever calls a plugin,
    // so a saved chapter still opens normally.
    if (await _downloadedOnlyModeOn()) {
      throw const DownloadedOnlyModeException();
    }
    final plugin =
        await (_db.select(_db.plugins)
              ..where((t) => t.id.equals(pluginId))
              ..limit(1))
            .getSingleOrNull();

    if (plugin != null && !await _trust.isTrusted(plugin)) {
      // The stored JS is not the build that was installed. Refuse to run
      // it rather than asking — by the time we could ask, deciding
      // requires reading the code, which is not a question to put to a
      // user mid-tap. Reinstalling from the repo restores trust.
      throw UntrustedPluginException(pluginId);
    }
    if (plugin == null) {
      throw PluginException(
        pluginId: pluginId,
        message: 'Plugin not installed',
      );
    }
    if (!plugin.enabled) {
      throw PluginException(pluginId: pluginId, message: 'Plugin is disabled');
    }

    // Per-plugin settings — schema parse cached per session (still
    // runs on main; cheap after the first time).
    final cached = _schemaCache[pluginId];
    List<SettingSchema> schema;
    if (cached != null && cached.jsCode == plugin.jsCode) {
      schema = cached.schema;
    } else {
      if (!plugin.jsCode.contains('settings')) {
        schema = const [];
      } else {
        schema = await extractSettingsSchema(plugin.jsCode);
      }
      _schemaCache[pluginId] = (jsCode: plugin.jsCode, schema: schema);
    }
    final persisted = await _settingsService.getMany(pluginId);
    final merged = <String, String>{
      for (final entry in schema) entry.key: entry.defaultValue,
      ...persisted,
    };

    // Hand off to the worker — everything heavy (JS engine, HTML
    // parsing, regex passes) runs off the main isolate from here on.
    final result = await _worker.invoke(
      pluginId: pluginId,
      jsCode: plugin.jsCode,
      method: method,
      args: args,
      settings: merged,
    );
    // It answered, so it is responding. Say so here, at the one point
    // every plugin call passes through.
    //
    // The flag was written by the library sweep and cleared by NOTHING
    // else, so a source could be browsed, searched and read from all day
    // while still wearing "not responding" — and a source with no
    // library novels is never swept at all, which made the badge
    // permanent. A successful call is stronger evidence than the sweep's
    // absence of one.
    unawaited(_clearFailingSource(pluginId));
    return result;
  }

  /// Drops [pluginId] from the failing-sources map, if it is in it.
  ///
  /// Reads first and returns without writing in the overwhelmingly
  /// common case of a healthy source, so this costs one small indexed
  /// read on a path that just finished a network round-trip. Failures
  /// here are ignored: health tracking must never break a call that
  /// worked.
  Future<void> _clearFailingSource(String pluginId) async {
    try {
      final settings = AppSettingsService(_db);
      // Fast path OUTSIDE a transaction: almost every call lands here,
      // and a healthy source must not pay for a transaction it does not
      // need.
      if (!(await settings.getFailingSources()).containsKey(pluginId)) return;
      // The write is a read-modify-write on one JSON blob shared by
      // every source, so two sources recovering at once could drop one
      // another's removal. Re-read inside the transaction rather than
      // trusting the value from the fast path above.
      await _db.transaction(() async {
        final failing = await settings.getFailingSources();
        if (!failing.containsKey(pluginId)) return;
        await settings.setFailingSources(
          Map<String, DateTime>.from(failing)..remove(pluginId),
        );
      });
    } catch (_) {}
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
}
