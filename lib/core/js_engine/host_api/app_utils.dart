// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// `app.utils.*` helpers.
//
// Unlike `app.request` and `app.parseHtml`, these don't need a Dart
// bridge — they're pure-JS utilities for things plugin authors do
// repeatedly: clean whitespace, resolve URLs, parse dates.
//
// Synchronous — no `await` required at the call site.
//
//   const t = app.utils.cleanText('   hello\n  world  ');  // 'hello world'
//   const u = app.utils.absoluteUrl('https://x.com/a/b', '../c');  // 'https://x.com/a/c'
//   const d = app.utils.parseDate('2024-01-15');  // ISO string or null

import '../js_runtime.dart';

const String _bootstrap = r'''
(function () {
  if (typeof globalThis.app === 'undefined') globalThis.app = {};
  if (typeof globalThis.app.utils === 'undefined') globalThis.app.utils = {};

  // Trim + collapse internal whitespace runs to a single space. Does
  // NOT do unicode normalisation (NFC) — left for plugins that need it
  // because most don't.
  globalThis.app.utils.cleanText = function (s) {
    if (s == null) return '';
    return String(s).trim().replace(/\s+/g, ' ');
  };

  // Resolves a possibly-relative URL against a base. We write this
  // by hand because QuickJS does not ship the WHATWG URL constructor.
  //
  // Handles the cases that matter for novel scraping:
  //   - already-absolute (http/https) → returned as-is
  //   - protocol-relative ("//cdn.x.com/y") → inherit base scheme
  //   - origin-relative ("/foo") → append to base origin
  //   - path-relative ("foo", "../foo") → resolve against base path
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
    // Path-relative. Split base into origin + path FIRST so the
    // authority can never be lost or popped (the old code split the
    // whole URL on '/', which mangled a bare-origin base like
    // "https://x.com" into "https:/a" and could pop the host on "..").
    var m = base.match(/^(https?:\/\/[^\/]+)(\/[^?#]*)?/i);
    var origin = m ? m[1] : '';
    var path = (m && m[2]) ? m[2] : '/';
    path = path.replace(/\/[^\/]*$/, '/'); // drop the last (file) segment
    var parts = (path + rel).split('/');
    var out = [];
    for (var i = 0; i < parts.length; i++) {
      if (parts[i] === '..') {
        // Pop a real segment, never past the leading '' (root).
        if (out.length > 1 && out[out.length - 1] !== '') out.pop();
      } else if (parts[i] !== '.') {
        out.push(parts[i]);
      }
    }
    return origin + out.join('/');
  };

  // Date parser. Accepts:
  //   - ISO 8601 strings ('2024-01-15', '2024-01-15T10:30:00Z')
  //   - RFC 2822 strings ('Mon, 15 Jan 2024 10:30:00 GMT')
  //   - Numeric timestamps (seconds or milliseconds since epoch)
  //
  // Returns an ISO 8601 string on success, `null` on failure. Returning
  // a string (not a Date object) keeps the result JSON-serialisable so
  // plugin authors can include it directly in their return values.
  //
  // For source-specific custom formats (e.g., 'الأربعاء، 15 يناير'),
  // plugins should parse them manually or open a request to add a
  // helper here.
  globalThis.app.utils.parseDate = function (input) {
    if (input == null || input === '') return null;
    var d;
    if (typeof input === 'number') {
      // Distinguish seconds from milliseconds by magnitude. A 10-digit
      // epoch-seconds value (~1.7e9 today) is < 1e11; a 13-digit ms
      // value (~1.7e12) is >= 1e11. The old 1e13 cutoff mis-read every
      // real ms timestamp (any date before year 2286) as seconds.
      d = new Date(input < 1e11 ? input * 1000 : input);
    } else {
      d = new Date(String(input));
    }
    if (isNaN(d.getTime())) return null;
    return d.toISOString();
  };
})();
''';

/// Installs `app.utils.{cleanText, absoluteUrl, parseDate}` on
/// [runtime]. Pure JS — no Dart bridge.
Future<void> setupAppUtils(JsRuntime runtime) async {
  await runtime.evaluateOrThrow(_bootstrap);
}
