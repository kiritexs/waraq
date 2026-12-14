// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// A repo that never answers must not hold the Extensions list hostage.
//
// There ARE timeouts on the shared Dio — connect 15 s, receive 30 s —
// but `receiveTimeout` is not a deadline. Dio's own documentation says
// it measures "the duration during data transfer of each byte event,
// rather than the total duration of the receiving". A server that
// dribbles one byte every 29 seconds therefore keeps a request alive
// indefinitely, and nothing above it ever gives up.
//
// That matters most in `listAvailable`, which `Future.wait`s across
// EVERY enabled repo and swallows per-repo errors. One unresponsive repo
// meant the whole Available list never resolved — and because the
// failure is silent, a hung repo looked exactly like a slow one: a
// spinner, forever, with no error and nothing to retry.

import 'dart:async';
import 'dart:convert';

import 'package:cookie_jar/cookie_jar.dart';
import 'package:dio/dio.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:novel/core/database/database.dart';
import 'package:novel/core/network/app_dio.dart';
import 'package:novel/core/plugins/plugin_installer.dart';
import 'package:novel/features/plugin_repos/data/plugin_repo_service.dart';

/// Answers [responses]; for any URL in [blackHoles], never answers at
/// all — the request future simply never completes, which is what a
/// trickling or wedged server looks like from up here.
class _BlackHoleInterceptor extends Interceptor {
  _BlackHoleInterceptor({required this.responses, required this.blackHoles});

  final Map<String, String> responses;
  final Set<String> blackHoles;

  /// The token handed to each black-holed request, so a test can assert
  /// the socket was torn down rather than left running. Kept as the
  /// token rather than a "was cancelled" flag on purpose: `isCancelled`
  /// is set synchronously by `cancel()`, whereas `whenCancel` resolves a
  /// microtask later and racing it made this assertion flaky.
  final Map<String, CancelToken> tokens = {};

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    final url = options.uri.toString();
    if (blackHoles.contains(url)) {
      final token = options.cancelToken;
      if (token != null) tokens[url] = token;
      return; // never resolve, never reject
    }
    final body = responses[url];
    if (body == null) {
      handler.reject(
        DioException(
          requestOptions: options,
          type: DioExceptionType.unknown,
          message: 'No stubbed response for $url',
        ),
      );
      return;
    }
    handler.resolve(
      Response<String>(
        requestOptions: options,
        statusCode: 200,
        data: body,
        headers: Headers.fromMap({
          'content-type': ['application/json; charset=utf-8'],
        }),
      ),
    );
  }
}

String _manifest(String name, String pluginId) => jsonEncode({
  'name': name,
  'plugins': [
    {
      'id': pluginId,
      'name': pluginId,
      'language': 'ar',
      'version': '1.0.0',
      'codeUrl': 'https://good.test/$pluginId.js',
    },
  ],
});

void main() {
  const goodUrl = 'https://good.test/index.min.json';
  const deadUrl = 'https://dead.test/index.min.json';

  late AppDatabase db;
  late _BlackHoleInterceptor stub;
  late PluginRepoService service;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    stub = _BlackHoleInterceptor(
      responses: {goodUrl: _manifest('Good repo', 'good-plugin')},
      blackHoles: {deadUrl},
    );
    final dio = buildAppDio(cookieJar: CookieJar())
      ..interceptors.insert(0, stub);
    service = PluginRepoService(
      db: db,
      dio: dio,
      installer: PluginInstaller(db),
      // Short so the test does not sit through the shipping budget. The
      // property under test is that a deadline EXISTS and is enforced,
      // not what its value is.
      fetchDeadline: const Duration(milliseconds: 300),
    );
  });
  tearDown(() => db.close());

  Future<void> seedRepo(String url, {required bool enabled}) => db
      .into(db.pluginRepos)
      .insert(PluginReposCompanion.insert(url: url, enabled: Value(enabled)));

  test('one dead repo does not stop the others being listed', () async {
    await seedRepo(goodUrl, enabled: true);
    await seedRepo(deadUrl, enabled: true);

    final available = await service.listAvailable().timeout(
      const Duration(seconds: 5),
      onTimeout: () => fail('listAvailable never returned — no deadline'),
    );

    expect(
      available.map((p) => p.entry.id),
      ['good-plugin'],
      reason: 'the responsive repo should still be listed',
    );
  });

  test('and the dead request is cancelled, not left running', () async {
    // A deadline that only stops WAITING still leaves the socket open,
    // reading the user's data for a result nobody will use.
    await seedRepo(deadUrl, enabled: true);

    await service.listAvailable().timeout(
      const Duration(seconds: 5),
      onTimeout: () => fail('listAvailable never returned — no deadline'),
    );

    expect(
      stub.tokens[deadUrl],
      isNotNull,
      reason: 'no cancel token reached the request at all',
    );
    expect(
      stub.tokens[deadUrl]!.isCancelled,
      isTrue,
      reason: 'the deadline gave up waiting but left the request running',
    );
  });

  test('adding a repo that never answers fails instead of hanging', () async {
    await expectLater(
      service
          .addRepo(deadUrl)
          .timeout(
            const Duration(seconds: 5),
            onTimeout: () => fail('addRepo never returned — no deadline'),
          ),
      throwsA(isA<PluginRepoInvalidException>()),
    );
    // And nothing was persisted for a repo that never validated.
    expect(await db.select(db.pluginRepos).get(), isEmpty);
  });

  test('installing from a repo that never answers fails too', () async {
    // The install path downloads `codeUrl` through `guardedFetch`, which
    // is a different call site from the manifest fetch — it needs its
    // own deadline or the Install button spins forever.
    const codeUrl = 'https://dead.test/plugin.js';
    stub.blackHoles.add(codeUrl);
    await seedRepo(goodUrl, enabled: true);

    await expectLater(
      service
          .installFromAvailable(
            AvailablePlugin(
              entry: const RepoManifestEntry(
                id: 'p',
                name: 'P',
                language: 'ar',
                version: '1.0.0',
                codeUrl: codeUrl,
              ),
              repoId: 1,
              repoUrl: goodUrl,
              repoName: 'Good repo',
            ),
          )
          .timeout(
            const Duration(seconds: 5),
            onTimeout: () => fail('install never returned — no deadline'),
          ),
      throwsA(isA<TimeoutException>()),
    );
  });
}
