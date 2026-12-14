// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// User-Agent: the built-in default, a process-wide live override store,
// and the Dio interceptor that applies it to every request.
//
// Why a sync store instead of reading the setting per request: the
// interceptor runs on every request and Dio's interceptor chain is
// sync-first, but the user's UA setting lives in Drift (async). So we keep
// a process-wide value, hydrate it from the setting at startup, and push
// new values in whenever the user edits it (see `dioProvider`). No Dio
// rebuild is needed — the interceptor just reads `current` each request.
//
// Precedence: a Cloudflare per-host pinned UA still overrides this — the
// `CloudflareInterceptor` is registered AFTER `UserAgentInterceptor` and
// re-sets the header for solved hosts, because that host's `cf_clearance`
// cookie is bound to the exact UA that solved it.

import 'package:dio/dio.dart';

/// Default User-Agent for Dio's plain-HTTP traffic — a REAL, current
/// mobile-Chrome string (Chrome's frozen "Android 10; K" reduced format,
/// what every modern Android Chrome sends). It MUST look like a mainstream
/// browser: many sources serve a hard "you have been blocked" page to
/// non-browser UAs, which is what the old `Novel/0.0.1 (+github)` string
/// triggered. This is also the FALLBACK whenever the user hasn't set a
/// custom UA (Settings → Advanced).
///
/// IMPORTANT — the Cloudflare solve WebView does NOT use this value. It
/// deliberately keeps its NATIVE UA so Android emits the matching
/// `sec-ch-ua` Client-Hints (overriding the WebView UA drops them, and CF
/// blocks the resulting UA-vs-hints mismatch — see
/// `cloudflare_webview_screen.dart`). After a solve we extract the
/// WebView's native `navigator.userAgent` and pin THAT (with the earned
/// `cf_clearance`) per-host via `CloudflareInterceptor`. Keep this current;
/// a stale Chrome version is itself a weak bot signal.
const String defaultUserAgent =
    'Mozilla/5.0 (Linux; Android 10; K) AppleWebKit/537.36 '
    '(KHTML, like Gecko) Chrome/149.0.0.0 Mobile Safari/537.36';

/// Trims whitespace and strips surrounding matching quotes from a pasted
/// value. People copy UA / cookie strings out of source code, shell
/// snippets, or chat (e.g. `'Mozilla/…'` or `"…"`) — the quotes aren't
/// part of the value and would silently break Cloudflare UA/cookie
/// matching. Loops so nested quotes (`"'…'"`) are fully removed.
String stripSurroundingQuotes(String s) {
  var v = s.trim();
  while (v.length >= 2) {
    final first = v[0];
    final last = v[v.length - 1];
    if ((first == "'" && last == "'") || (first == '"' && last == '"')) {
      v = v.substring(1, v.length - 1).trim();
    } else {
      break;
    }
  }
  return v;
}

/// Process-wide holder for the effective default User-Agent. Read
/// synchronously by [UserAgentInterceptor]; kept in sync with the user's
/// setting by `dioProvider`.
class UserAgentStore {
  UserAgentStore._();

  /// Singleton — the interceptor and the settings bridge share one value.
  static final UserAgentStore instance = UserAgentStore._();

  String _value = defaultUserAgent;

  /// The UA sent with every request that isn't a solved Cloudflare host.
  String get current => _value;

  /// Sets the effective UA. A null/blank value resets to [defaultUserAgent]
  /// so a cleared setting can never produce an empty `User-Agent` header.
  void set(String? ua) {
    final v = stripSurroundingQuotes(ua ?? '');
    _value = v.isEmpty ? defaultUserAgent : v;
  }
}

/// Sets the `User-Agent` header from [UserAgentStore] on every request
/// that does not name its own.
///
/// A plugin may name its own, for its own site. Some sites behind
/// Cloudflare challenge a Chrome User-Agent arriving over Dart's TLS stack
/// — the mismatch is the bot signal — but serve the same request under a
/// plainly non-browser UA. Measured over dart:io: Royal Road, NovelFull and
/// FreeWebNovel all answer the app's Chrome UA with a 403 challenge and a
/// non-browser UA with the page. Overwriting the plugin's choice made those
/// sources unreachable however the plugin was written.
///
/// MUST be registered BEFORE [CloudflareInterceptor], so a UA pinned for a
/// Cloudflare-solved host still wins over both: the `cf_clearance` cookie
/// is bound to the UA that solved it.
class UserAgentInterceptor extends Interceptor {
  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    // Dio's header map is case-insensitive, so this also sees a plugin's
    // `user-agent`.
    final own = options.headers['User-Agent'];
    if (own is! String || own.trim().isEmpty) {
      options.headers['User-Agent'] = UserAgentStore.instance.current;
    }
    handler.next(options);
  }
}
