// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// `app.settings.get(key)` + `app.settings.set(key, value)` host API.
//
// `get` is synchronous — the host pre-loads all of the plugin's
// persisted settings (merged with schema defaults) into a JS-side
// map BEFORE the plugin's code runs. So `app.settings.get('mirror')`
// inside a `getPopular` body returns immediately without a Dart
// round-trip.
//
// `set` is async — it crosses the channel to Dart, the Dart side
// writes to the `plugin_settings` table, then resolves the Promise.
// We also update the in-memory map so subsequent `app.settings.get`
// reads observe the new value within the same plugin invocation.

import 'dart:convert';

import '../../plugins/plugin_settings_service.dart';
import '../js_runtime.dart';

/// JS bootstrap. References `globalThis.__appSettings` which the host
/// pre-populates with `JSON.stringify(map)` immediately before this
/// runs — see [setupAppSettings].
const String _bootstrap = r'''
(function () {
  if (typeof globalThis.app === 'undefined') globalThis.app = {};
  if (typeof globalThis.app.settings === 'undefined') globalThis.app.settings = {};
  if (typeof globalThis.__appSettings === 'undefined') globalThis.__appSettings = {};

  var __setId = 0;
  var __setCallbacks = {};

  globalThis.app.settings.get = function (key) {
    if (Object.prototype.hasOwnProperty.call(globalThis.__appSettings, key)) {
      return globalThis.__appSettings[key];
    }
    return null;
  };

  globalThis.app.settings.set = function (key, value) {
    return new Promise(function (resolve, reject) {
      __setId += 1;
      var id = '' + __setId;
      __setCallbacks[id] = { resolve: resolve, reject: reject };
      sendMessage('AppSettingsSet', JSON.stringify({
        id: id, key: key, value: '' + value
      }));
    });
  };

  globalThis.__appSettingsResolve = function (id, ok, err) {
    var cb = __setCallbacks[id];
    if (cb) {
      delete __setCallbacks[id];
      if (ok) cb.resolve(); else cb.reject(new Error(err));
    }
  };
})();
''';

/// Installs `app.settings.{get,set}` on [runtime]. Must be called AFTER
/// the plugin's persisted settings have been merged with schema
/// defaults — the merged map is passed via [initialSettings] and
/// stringified into the runtime as `globalThis.__appSettings`.
///
/// `app.settings.set(key, value)` writes to the `plugin_settings`
/// table via [service.setOne], updates `globalThis.__appSettings` so
/// subsequent `get` reads see the new value, then resolves the JS
/// Promise.
Future<void> setupAppSettings(
  JsRuntime runtime, {
  required String pluginId,
  required PluginSettingsService service,
  required Map<String, String> initialSettings,
}) async {
  // Pre-load the merged settings map into JS scope. Stringify as JSON
  // and eval so QuickJS gets a real object (not a string).
  await runtime.evaluateOrThrow(
    'globalThis.__appSettings = ${jsonEncode(initialSettings)};',
  );

  runtime.registerChannel('AppSettingsSet', (args) async {
    final map = args is Map ? args : const <String, dynamic>{};
    final id = (map['id'] as String?) ?? '';
    final key = (map['key'] as String?) ?? '';
    final value = (map['value'] as String?) ?? '';
    try {
      await service.setOne(pluginId, key, value);
      // Update the in-memory mirror so app.settings.get reads fresh.
      runtime.evaluate(
        'globalThis.__appSettings[${jsonEncode(key)}] = ${jsonEncode(value)};',
      );
      runtime.evaluate('__appSettingsResolve(${jsonEncode(id)}, true, null);');
    } catch (e) {
      runtime.evaluate(
        '__appSettingsResolve('
        '${jsonEncode(id)}, false, ${jsonEncode(e.toString())});',
      );
    }
  });

  await runtime.evaluateOrThrow(_bootstrap);
}
