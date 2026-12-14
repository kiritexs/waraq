// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Riverpod providers for the network layer.
//
// Both providers are async because cookie-jar setup needs `path_provider`
// (an async, async-only call). Consumers (plugin engine, Cloudflare
// bypass) are also async, so the friction is low.
//
// Test override pattern:
//   ProviderScope(
//     overrides: [
//       cookieJarProvider.overrideWith((_) async => CookieJar()),
//       dioProvider.overrideWith((ref) async {
//         final jar = await ref.watch(cookieJarProvider.future);
//         return buildAppDio(cookieJar: jar);
//       }),
//     ],
//   )

import 'package:cookie_jar/cookie_jar.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../settings/app_settings_service.dart';
import 'app_dio.dart';
import 'cloudflare/cloudflare_cookie_service.dart';
import 'cloudflare/cloudflare_store.dart';
import 'user_agent.dart';

/// Persistent cookie jar — survives app restarts. Domain-scoped,
/// so plugins on the same host share cookies.
final cookieJarProvider = FutureProvider<CookieJar>((ref) async {
  return buildCookieJar();
});

/// The shared Dio instance. Plugin engine (Phase 2.2) calls this for
/// every `app.request(url, opts)` invocation.
final dioProvider = FutureProvider<Dio>((ref) async {
  // Keep the live UA store synced to the user's setting. Set the listener
  // up synchronously (before any await); `fireImmediately` seeds it from
  // the current value, and every later edit flows straight to the running
  // Dio — its UserAgentInterceptor reads the store per request, so no
  // rebuild is needed. The store falls back to defaultUserAgent until the
  // setting stream first emits (well before any network request fires).
  ref.listen(userAgentProvider, (_, next) {
    final ua = next.valueOrNull;
    if (ua != null) UserAgentStore.instance.set(ua);
  }, fireImmediately: true);
  // Load any persisted Cloudflare UA pins BEFORE the Dio is handed out,
  // so the very first request to an already-solved host replays the
  // correct UA alongside its persisted cf_clearance cookie.
  await CloudflareStore.instance.hydrate();
  final jar = await ref.watch(cookieJarProvider.future);
  final dio = buildAppDio(cookieJar: jar);
  ref.onDispose(dio.close);
  return dio;
});

/// Applies + verifies manually-pasted (or WebView-extracted) Cloudflare
/// clearances. Used by the solve sheet.
final cloudflareCookieServiceProvider = FutureProvider<CloudflareCookieService>(
  (ref) async {
    final dio = await ref.watch(dioProvider.future);
    final jar = await ref.watch(cookieJarProvider.future);
    return CloudflareCookieService(dio: dio, cookieJar: jar);
  },
);
