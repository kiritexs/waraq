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

import 'app_dio.dart';

/// Persistent cookie jar — survives app restarts. Domain-scoped per
/// ARCHITECTURE.md §15.1, so plugins on the same host share cookies.
final cookieJarProvider = FutureProvider<CookieJar>((ref) async {
  return buildCookieJar();
});

/// The shared Dio instance. Plugin engine (Phase 2.2) calls this for
/// every `app.request(url, opts)` invocation.
final dioProvider = FutureProvider<Dio>((ref) async {
  final jar = await ref.watch(cookieJarProvider.future);
  final dio = buildAppDio(cookieJar: jar);
  ref.onDispose(dio.close);
  return dio;
});
