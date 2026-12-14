// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Process-wide store of the per-host User-Agent that solved a
// Cloudflare challenge.
//
// Cloudflare's `cf_clearance` cookie is bound to the EXACT User-Agent
// that solved the challenge — replay the cookie with a different UA and
// CF re-challenges immediately. So once a host is solved we must pin all
// subsequent requests to that host to the same UA. The cookie itself
// lives in the persistent `cookie_jar`; this store holds the matching
// UA string and is read synchronously by `CloudflareInterceptor.onRequest`.
//
// Singleton (like `NetworkRetryStatus`) because there is exactly one
// shared Dio + one interceptor in the app. Backed by SharedPreferences
// so a solved host survives restarts alongside its persisted cookie.

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class CloudflareStore {
  CloudflareStore._();

  static final CloudflareStore instance = CloudflareStore._();

  static const String _prefix = 'cf_ua::';

  /// host → User-Agent that solved that host's challenge.
  final Map<String, String> _uaByHost = {};

  /// Notifies listeners (e.g. an error banner) when a host's solved
  /// state changes — so a screen showing the CF error can react if the
  /// user solves from a different surface.
  final ValueNotifier<int> revision = ValueNotifier(0);

  Future<void>? _hydration;

  /// Loads persisted host→UA mappings once. Concurrent callers all await
  /// the SAME in-flight load (a shared Future) rather than racing — the
  /// previous `_hydrated = true` flag was set BEFORE the await, so a
  /// second caller could return with the map still empty and miss a pin
  /// on the very first request to an already-solved host.
  Future<void> hydrate() {
    return _hydration ??= _doHydrate();
  }

  Future<void> _doHydrate() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      for (final key in prefs.getKeys()) {
        if (!key.startsWith(_prefix)) continue;
        final ua = prefs.getString(key);
        if (ua != null && ua.isNotEmpty) {
          _uaByHost[key.substring(_prefix.length)] = ua;
        }
      }
    } catch (_) {
      // No prefs (some test envs) — runtime saves still work in-memory.
    }
  }

  /// The solved UA for [host], or null when the host was never solved.
  /// Synchronous — the interceptor calls this per request.
  String? userAgentFor(String host) => _uaByHost[host.toLowerCase()];

  bool isSolved(String host) => _uaByHost.containsKey(host.toLowerCase());

  /// Records that [host] was solved with [userAgent]; persists it.
  Future<void> save(String host, String userAgent) async {
    // An empty UA (a failed read) would mark the host solved while the
    // request's own User-Agent goes out with the cookie.
    if (userAgent.trim().isEmpty) return;
    final h = host.toLowerCase();
    _uaByHost[h] = userAgent;
    revision.value++;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('$_prefix$h', userAgent);
    } catch (_) {
      // In-memory mapping still applies for this session.
    }
  }

  /// Forgets [host] (e.g. the clearance expired and the user wants to
  /// re-solve). Removes the UA pin; the caller clears the cookie jar.
  Future<void> forget(String host) async {
    final h = host.toLowerCase();
    _uaByHost.remove(h);
    revision.value++;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('$_prefix$h');
    } catch (_) {
      // Nothing persisted — fine.
    }
  }

  /// Forgets every host — "Clear cookies": a pinned UA is only half of a
  /// clearance, and without its cookie it just marks the host solved when
  /// it is not.
  Future<void> forgetAll() async {
    final hosts = _uaByHost.keys.toList();
    _uaByHost.clear();
    revision.value++;
    try {
      final prefs = await SharedPreferences.getInstance();
      for (final h in hosts) {
        await prefs.remove('$_prefix$h');
      }
      for (final key in prefs.getKeys().toList()) {
        if (key.startsWith(_prefix)) await prefs.remove(key);
      }
    } catch (_) {
      // Nothing persisted — fine.
    }
  }

  /// Test-only reset so suites don't leak state into each other.
  @visibleForTesting
  void resetForTest() {
    _uaByHost.clear();
    _hydration = null;
    revision.value = 0;
  }
}
