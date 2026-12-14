// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Phase 5 tests — PluginRepoService.
//
// Asserts the core service behaviors that the UI relies on:
//   - addRepo validates the manifest before persisting; bad JSON throws
//     PluginRepoInvalidException and the repos table stays empty.
//   - addRepo + syncRepo upsert + bump lastSyncedAt.
//   - listAvailable aggregates manifest entries across enabled repos.
//   - installFromAvailable verifies sha256 and persists via PluginInstaller.
//
// Dio is mocked via a custom Interceptor — we never hit the real network.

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
import 'package:novel/features/plugin_repos/data/repo_names.dart';

class _StubResponseInterceptor extends Interceptor {
  _StubResponseInterceptor(this.responses);

  /// Map from full URL to raw body to return as 200 OK. Any URL not in
  /// the map throws a synthetic DioException so the test fails loudly.
  final Map<String, String> responses;

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    final url = options.uri.toString();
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

({AppDatabase db, Dio dio, PluginRepoService service}) _makeService(
  Map<String, String> stubbed,
) {
  final db = AppDatabase.forTesting(NativeDatabase.memory());
  final dio = buildAppDio(cookieJar: CookieJar());
  dio.interceptors.insert(0, _StubResponseInterceptor(stubbed));
  final installer = PluginInstaller(db);
  final service = PluginRepoService(db: db, dio: dio, installer: installer);
  return (db: db, dio: dio, service: service);
}

void main() {
  test(
    'addRepo throws on unparseable manifest and leaves the table empty',
    () async {
      final s = _makeService({'https://example.test/bad': 'not json'});
      expect(
        () => s.service.addRepo('https://example.test/bad'),
        throwsA(isA<PluginRepoInvalidException>()),
      );
      final rows = await s.db.select(s.db.pluginRepos).get();
      expect(rows, isEmpty);
      await s.db.close();
    },
  );

  test('addRepo persists the row + stamps lastSyncedAt', () async {
    final manifest = jsonEncode({
      'schema': 1,
      'repo': {'name': 'Test Repo'},
      'plugins': <Map<String, dynamic>>[],
    });
    final s = _makeService({'https://example.test/index.min.json': manifest});
    await s.service.addRepo('https://example.test/index.min.json');
    final rows = await s.db.select(s.db.pluginRepos).get();
    expect(rows.length, 1);
    expect(rows.first.url, 'https://example.test/index.min.json');
    expect(rows.first.name, 'Test Repo');
    expect(rows.first.lastSyncedAt, isNotNull);
    await s.db.close();
  });

  test('restoreRepo undoes removeRepo exactly — same row, same id', () async {
    final manifest = jsonEncode({
      'schema': 1,
      'repo': {'name': 'Test Repo'},
      'plugins': <Map<String, dynamic>>[],
    });
    const url = 'https://example.test/index.min.json';
    final s = _makeService({url: manifest});
    await s.service.addRepo(url);
    final original = (await s.db.select(s.db.pluginRepos).get()).single;

    await s.service.removeRepo(original.id);
    expect(await s.db.select(s.db.pluginRepos).get(), isEmpty);

    await s.service.restoreRepo(original);
    expect((await s.db.select(s.db.pluginRepos).get()).single, original);
    await s.db.close();
  });

  test('syncRepo re-fetches and writes lastSyncedAt', () async {
    final manifest = jsonEncode({
      'repo': {'name': 'Test Repo'},
      'plugins': <Map<String, dynamic>>[],
    });
    final s = _makeService({'https://example.test/repo': manifest});
    await s.service.addRepo('https://example.test/repo');
    final initial = (await s.db.select(s.db.pluginRepos).get()).first;

    // Drift stores DateTime as int seconds, so a synchronous add→sync
    // can land in the same second and look identical. Clear the
    // timestamp first to make the bump unambiguous.
    await (s.db.update(s.db.pluginRepos)..where((t) => t.id.equals(initial.id)))
        .write(const PluginReposCompanion(lastSyncedAt: Value(null)));
    expect(
      (await s.db.select(s.db.pluginRepos).get()).first.lastSyncedAt,
      isNull,
    );

    await s.service.syncRepo(initial.id);
    final refreshed = (await s.db.select(s.db.pluginRepos).get()).first;
    expect(refreshed.lastSyncedAt, isNotNull);
    await s.db.close();
  });

  group('per-language repository names', () {
    const url = 'https://example.test/index.min.json';
    const hibrAr = 'حبر'; // حبر
    String manifest({Map<String, String>? names}) => jsonEncode({
      'repo': {'name': 'Hibr', 'names': ?names},
      'plugins': [
        {
          'id': 'src',
          'name': 'Source',
          'version': '1.0.0',
          'language': 'ar',
          'codeUrl': 'plugins/src.js',
        },
      ],
    });

    test('adding stores them; a later sync replaces or clears them', () async {
      final stubbed = {
        url: manifest(names: {'ar': hibrAr}),
      };
      final s = _makeService(stubbed);
      addTearDown(s.db.close);

      await s.service.addRepo(url);
      var row = (await s.db.select(s.db.pluginRepos).get()).single;
      expect(row.name, 'Hibr');
      expect(row.displayNameIn('ar'), hibrAr);
      expect(row.displayNameIn('en'), 'Hibr');

      // The repository dropped its translation: a sync must not keep a
      // stale one.
      stubbed[url] = manifest();
      await s.service.syncRepo(row.id);
      row = (await s.db.select(s.db.pluginRepos).get()).single;
      expect(row.localizedNames, isNull);
      expect(row.displayNameIn('ar'), 'Hibr');
    });

    test('the available list carries them to each plugin', () async {
      final s = _makeService({
        url: manifest(names: {'ar': hibrAr}),
      });
      addTearDown(s.db.close);
      await s.service.addRepo(url);

      final available = (await s.service.listAvailable()).single;
      expect(available.repoNameIn('ar'), hibrAr);
      expect(available.repoNameIn('en'), 'Hibr');
    });
  });

  test(
    'a repository turned off lists nothing; turned on, it lists again',
    () async {
      // A backup can restore a repository as off; the repos screen is where
      // it is turned back on.
      final manifest = jsonEncode({
        'repo': {'name': 'Repo A'},
        'plugins': [
          {
            'id': 'plugin_a',
            'name': 'Plugin A',
            'version': '1.0.0',
            'language': 'en',
            'codeUrl': 'plugins/a/plugin.js',
            'checksum': 'sha256:aaa',
            'minAppVersion': '0.0.0',
          },
        ],
      });
      const url = 'https://example.test/a';
      final s = _makeService({url: manifest});
      await s.service.addRepo(url);
      final id = (await s.db.select(s.db.pluginRepos).get()).single.id;

      await s.service.setRepoEnabled(id, enabled: false);
      expect(await s.service.listAvailable(), isEmpty);
      expect(
        (await s.db.select(s.db.pluginRepos).get()).single.enabled,
        isFalse,
      );

      await s.service.setRepoEnabled(id, enabled: true);
      expect((await s.service.listAvailable()).map((a) => a.entry.id), [
        'plugin_a',
      ]);
      await s.db.close();
    },
  );

  test('listAvailable aggregates plugins across enabled repos', () async {
    final manifestA = jsonEncode({
      'repo': {'name': 'Repo A'},
      'plugins': [
        {
          'id': 'plugin_a',
          'name': 'Plugin A',
          'version': '1.0.0',
          'language': 'en',
          'codeUrl': 'plugins/a/plugin.js',
          'checksum': 'sha256:aaa',
          'minAppVersion': '0.0.0',
        },
      ],
    });
    final manifestB = jsonEncode({
      'repo': {'name': 'Repo B'},
      'plugins': [
        {
          'id': 'plugin_b',
          'name': 'Plugin B',
          'version': '2.0.0',
          'language': 'ar',
          'codeUrl': 'plugins/b/plugin.js',
          'checksum': 'sha256:bbb',
          'minAppVersion': '0.0.0',
        },
      ],
    });
    final s = _makeService({
      'https://example.test/a': manifestA,
      'https://example.test/b': manifestB,
    });
    await s.service.addRepo('https://example.test/a');
    await s.service.addRepo('https://example.test/b');

    final available = await s.service.listAvailable();
    final ids = available.map((a) => a.entry.id).toSet();
    expect(ids, {'plugin_a', 'plugin_b'});
    final repoNames = available.map((a) => a.repoName).toSet();
    expect(repoNames, {'Repo A', 'Repo B'});
    await s.db.close();
  });

  test(
    'installFromAvailable verifies sha256 and persists via PluginInstaller',
    () async {
      // Pick a JS body and compute its hash up-front.
      const jsCode = 'module.exports = { id: "stub", name: "Stub" };';
      final checksum = PluginRepoService.computeSha256(jsCode);
      final manifest = jsonEncode({
        'repo': {'name': 'Stub Repo'},
        'plugins': [
          {
            'id': 'stub',
            'name': 'Stub',
            'version': '1.0.0',
            'language': 'en',
            'codeUrl': 'plugin.js',
            'checksum': 'sha256:$checksum',
            'minAppVersion': '0.0.0',
          },
        ],
      });
      final s = _makeService({
        'https://example.test/stub/index.min.json': manifest,
        'https://example.test/stub/plugin.js': jsCode,
      });
      await s.service.addRepo('https://example.test/stub/index.min.json');
      final available = await s.service.listAvailable();
      expect(available.length, 1);

      await s.service.installFromAvailable(available.first);

      final installed = await s.db.select(s.db.plugins).get();
      expect(installed.length, 1);
      expect(installed.first.id, 'stub');
      expect(installed.first.jsCode, jsCode);
      expect(installed.first.version, '1.0.0');
      await s.db.close();
    },
  );

  test(
    'installFromAvailable throws PluginChecksumException on mismatch',
    () async {
      const jsCode = 'module.exports = {};';
      final manifest = jsonEncode({
        'repo': {'name': 'Bad Checksum Repo'},
        'plugins': [
          {
            'id': 'bad',
            'name': 'Bad',
            'version': '1.0.0',
            'language': 'en',
            'codeUrl': 'plugin.js',
            'checksum':
                'sha256:0000000000000000000000000000000000000000000000000000000000000000',
            'minAppVersion': '0.0.0',
          },
        ],
      });
      final s = _makeService({
        'https://example.test/bad/index.min.json': manifest,
        'https://example.test/bad/plugin.js': jsCode,
      });
      await s.service.addRepo('https://example.test/bad/index.min.json');
      final available = await s.service.listAvailable();
      expect(
        () => s.service.installFromAvailable(available.first),
        throwsA(isA<PluginChecksumException>()),
      );
      // Nothing got persisted.
      final installed = await s.db.select(s.db.plugins).get();
      expect(installed, isEmpty);
      await s.db.close();
    },
  );

  test(
    'removeRepo deletes the row; previously-installed plugins are unaffected',
    () async {
      final manifest = jsonEncode({
        'repo': {'name': 'Will Be Removed'},
        'plugins': <Map<String, dynamic>>[],
      });
      final s = _makeService({'https://example.test/r': manifest});
      await s.service.addRepo('https://example.test/r');
      // Pre-install a fake plugin so we can confirm it survives removal.
      final installer = PluginInstaller(s.db);
      await installer.install(
        id: 'pre_existing',
        name: 'Pre Existing',
        language: 'en',
        version: '1.0.0',
        repoUrl: 'https://example.test/r',
        jsCode: '/* stub */',
      );

      final repo = (await s.db.select(s.db.pluginRepos).get()).first;
      await s.service.removeRepo(repo.id);

      final remainingRepos = await s.db.select(s.db.pluginRepos).get();
      expect(remainingRepos, isEmpty);
      final remainingPlugins = await s.db.select(s.db.plugins).get();
      expect(remainingPlugins.length, 1);
      expect(remainingPlugins.first.id, 'pre_existing');
      await s.db.close();
    },
  );
}
