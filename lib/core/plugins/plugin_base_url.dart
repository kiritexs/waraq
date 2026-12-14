// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Reading a plugin's declared `baseUrl` out of its source.
//
// The plugin contract only says a plugin exports a
// `baseUrl`; plugins write it three ways, and the first version of this
// read only the first, so the WebView ("globe") action and the site line
// in Browse failed for 20 of the 22 plugins in our own repo:
//
//   baseUrl: 'https://kolnovel.com'               a literal
//   "baseUrl": "https://hizomanga.net"            a quoted key (a CFG block)
//   baseUrl: BASE  +  const BASE = 'https://…'    a named constant
//
// [baseUrlFromJs] reads those from the text, which costs nothing and runs
// for every row of a list. [resolveBaseUrl] — for the one-off WebView
// action — falls back to running the plugin in the sandbox and reading
// the value it actually exports, so any other shape still works there.
//
// The text reader returns null rather than guessing when the value is
// computed at runtime. Callers show the source without a site line;
// nothing breaks.

import 'sandboxed_eval.dart';

final _literal = RegExp(
  r'''['"]?\bbaseUrl['"]?\s*:\s*['"](https?://[^'"\s]+)['"]''',
);
final _named = RegExp(r'''\bbaseUrl\s*:\s*([A-Za-z_$][\w$]*)\s*[,}\n]''');

/// The `baseUrl` declared in [jsCode] — as a literal, under a quoted key,
/// or through a named string constant — or null.
String? baseUrlFromJs(String jsCode) {
  final literal = _literal.firstMatch(jsCode);
  if (literal != null) return literal.group(1);
  final named = _named.firstMatch(jsCode)?.group(1);
  if (named == null) return null;
  final definition = RegExp(
    '(?:const|let|var)\\s+${RegExp.escape(named)}\\s*=\\s*'
    '[\'"](https?://[^\'"\\s]+)[\'"]',
  ).firstMatch(jsCode);
  return definition?.group(1);
}

/// [baseUrlFromJs], and when the text does not say, the `baseUrl` the
/// plugin actually exports — read by running it in the sandbox (no host
/// APIs, hard deadline; see `sandboxed_eval.dart`). Null when neither
/// gives an http(s) URL. [evaluate] is for tests: QuickJS does not start
/// under `flutter test`.
Future<String?> resolveBaseUrl(
  String jsCode, {
  Future<String?> Function(String jsCode, String expression) evaluate =
      _evaluateSandboxed,
}) async {
  final fromText = baseUrlFromJs(jsCode);
  if (fromText != null) return fromText;
  final exported = await evaluate(
    jsCode,
    'String(((globalThis.module || {}).exports || {}).baseUrl || "")',
  );
  final uri = exported == null ? null : Uri.tryParse(exported.trim());
  if (uri == null || !(uri.isScheme('http') || uri.isScheme('https'))) {
    return null;
  }
  return uri.hasAuthority && uri.host.isNotEmpty ? uri.toString() : null;
}

/// The bare host of [jsCode]'s `baseUrl` — `novelbin.com`, not
/// `https://novelbin.com/`.
///
/// This is what goes under a source's name in Browse: the user is
/// picking where to read FROM, and the site is the thing they recognise
/// and the thing that gets blocked, rate-limited or Cloudflare-walled.
/// `www.` is dropped because it is never the distinguishing part.
String? hostFromJs(String jsCode) {
  final raw = baseUrlFromJs(jsCode);
  if (raw == null || raw.isEmpty) return null;
  final host = Uri.tryParse(raw)?.host;
  if (host == null || host.isEmpty) return null;
  return host.startsWith('www.') ? host.substring(4) : host;
}

Future<String?> _evaluateSandboxed(String jsCode, String expression) =>
    evaluateSandboxed(jsCode, expression);
