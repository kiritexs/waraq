// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// `app.request(url, opts) → Promise<string>` host API.
//
// Wires the JS Promise-based fetch API to the shared Dart `Dio`
// instance.
//
// Mechanism:
//   1. JS calls `app.request(url, opts)` which creates a Promise,
//      stashes its resolve/reject in `__reqCallbacks` keyed by an id,
//      and emits `sendMessage('AppRequest', {id, url, opts})`.
//   2. Dart's channel handler (registered below) receives the message,
//      performs the Dio request with `extra['pluginId']` set so the
//      logging interceptor tags it.
//   3. On completion, Dart calls `runtime.evaluate('__appReqResolve(id, body)')`
//      (or `__appReqReject`) which resolves the Promise back in JS.

import 'dart:convert';

import 'package:dio/dio.dart';

import '../../network/url_guard.dart';
import '../js_runtime.dart';
import '../../network/guarded_fetch.dart';

/// JS bootstrap injected before plugin code. Defines `app.request`
/// (returns a Promise) plus the internal `__appReqResolve` /
/// `__appReqReject` callbacks Dart calls to resolve those Promises.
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
      sendMessage('AppRequest', JSON.stringify({
        id: id,
        url: url,
        opts: opts || {}
      }));
    });
  };

  globalThis.__appReqResolve = function (id, body) {
    var cb = __reqCallbacks[id];
    if (cb) {
      delete __reqCallbacks[id];
      cb.resolve(body);
    }
  };

  globalThis.__appReqReject = function (id, error) {
    var cb = __reqCallbacks[id];
    if (cb) {
      delete __reqCallbacks[id];
      cb.reject(new Error(error));
    }
  };
})();
''';

/// Installs `app.request(url, opts) → Promise<string>` on [runtime].
/// All requests go through [dio]; [pluginId] tags `request.extra` so
/// the logging interceptor can identify the source.
Future<void> setupAppRequest(
  JsRuntime runtime,
  Dio dio, {
  required String pluginId,
}) async {
  runtime.registerChannel('AppRequest', (args) async {
    final map = args is Map ? args : const <String, dynamic>{};
    final id = (map['id'] as String?) ?? '';
    final url = (map['url'] as String?) ?? '';
    final opts =
        (map['opts'] as Map?)?.cast<String, dynamic>() ??
        const <String, dynamic>{};

    final method = (opts['method'] as String?)?.toUpperCase() ?? 'GET';
    final headers = sanitizePluginHeaders(
      (opts['headers'] as Map?)?.cast<String, dynamic>(),
    );
    final body = opts['body'];

    try {
      // SSRF guard, re-run on EVERY redirect hop — a one-shot check on
      // the initial URL was bypassable via a 302 to localhost/LAN.
      final response = await guardedFetch<String>(
        dio,
        url,
        data: body,
        options: Options(
          method: method,
          headers: headers,
          extra: {'pluginId': pluginId},
          // Plugins routinely care about non-2xx responses (e.g. 404
          // for "novel not found"). Let everything < 600 through; the
          // status is surfaced to JS as `.status` / `.ok`.
          validateStatus: (status) => status != null && status < 600,
        ),
      );
      final data = response.data ?? '';
      if (data.length > kMaxPluginResponseBytes) {
        runtime.evaluate(
          '__appReqReject(${jsonEncode(id)}, '
          '${jsonEncode('Response too large (${data.length} bytes)')});',
        );
        return;
      }
      final encodedId = jsonEncode(id);
      final encodedBody = jsonEncode(data);
      runtime.evaluate('__appReqResolve($encodedId, $encodedBody);');
    } catch (e) {
      final encodedId = jsonEncode(id);
      final encodedError = jsonEncode(e.toString());
      runtime.evaluate('__appReqReject($encodedId, $encodedError);');
    }
  });

  await runtime.evaluateOrThrow(_appRequestBootstrap);
}
