// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// The whole plugin chain, for real: the bundled test plugin installed into
// the database, then every plugin method run through PluginService, the
// worker isolate, QuickJS and the app.* host API, with Dio answering from
// the fixture pages instead of the network; and its settings schema read
// by running it in the sandbox.
//
// An integration test, not a unit test: QuickJS's native library doesn't
// load under plain `flutter test`, only inside a real app build. Run it
// on Windows from the project folder:
//
//   flutter test integration_test/plugin_pipeline_test.dart -d windows
//
// (Android works too once the fixture folder is reachable; the test reads
// the fixtures from disk so they never ship inside the app.)

import 'dart:io';

import 'package:cookie_jar/cookie_jar.dart';
import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:novel/core/database/database.dart';
import 'package:novel/core/network/app_dio.dart';
import 'package:novel/core/plugins/plugin_installer.dart';
import 'package:novel/core/plugins/plugin_service.dart';
import 'package:novel/core/plugins/plugin_settings_schema.dart';
import 'package:novel/core/plugins/plugin_settings_service.dart';
import 'package:path/path.dart' as p;

const _id = 'test_source';
const _novel = 'https://example-novels.test/novel/the-iron-vow';

/// `test/fixtures/test_plugin/`, found by walking up from the working
/// folder and from the running app to the project folder.
Directory _fixtures() {
  for (final start in [
    Directory.current.path,
    File(Platform.resolvedExecutable).parent.path,
  ]) {
    var dir = Directory(start).absolute;
    while (true) {
      final candidate = Directory(
        p.join(dir.path, 'test', 'fixtures', 'test_plugin'),
      );
      if (candidate.existsSync()) return candidate;
      final up = dir.parent;
      if (up.path == dir.path) break;
      dir = up;
    }
  }
  throw StateError('test/fixtures/test_plugin not found: run from the project');
}

/// Answers the test plugin's requests from the fixture pages.
class _Fixtures extends Interceptor {
  _Fixtures(this._pages);

  final Map<RegExp, String> _pages;

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    final url = options.uri.toString();
    for (final page in _pages.entries) {
      if (page.key.hasMatch(url)) {
        handler.resolve(
          Response<String>(
            requestOptions: options,
            statusCode: 200,
            data: page.value,
            headers: Headers.fromMap({
              'content-type': ['text/html; charset=utf-8'],
            }),
          ),
        );
        return;
      }
    }
    // Anything else would reach the real network: fail loudly instead.
    handler.reject(
      DioException(requestOptions: options, error: 'no fixture for $url'),
    );
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  late PluginService service;

  setUpAll(() async {
    final dir = _fixtures();
    String read(String name) => File(p.join(dir.path, name)).readAsStringSync();

    db = AppDatabase.forTesting(NativeDatabase.memory());
    await PluginInstaller(db).install(
      id: _id,
      name: 'Test Source',
      language: 'en',
      version: '1.0.0',
      repoUrl: 'https://example-novels.test/repo',
      jsCode: read('plugin.js'),
    );

    final dio = buildAppDio(cookieJar: CookieJar());
    dio.interceptors.insert(
      0,
      _Fixtures({
        RegExp(r'/popular'): read('popular.html'),
        RegExp(r'/latest'): read('latest.html'),
        RegExp(r'/search'): read('search.html'),
        RegExp(r'/novel/the-iron-vow/chapter-'): read('chapter.html'),
        RegExp(r'/novel/the-iron-vow$'): read('novel.html'),
      }),
    );
    service = PluginService(
      db: db,
      dio: dio,
      settingsService: PluginSettingsService(db),
    );
  });

  tearDownAll(() async {
    service.dispose();
    await db.close();
  });

  test('the plugin is installed', () async {
    final installed = await PluginInstaller(db).get(_id);
    expect(installed?.id, _id);
  });

  group('getPopular', () {
    late List<Map<String, dynamic>> popular;
    setUpAll(() async => popular = await service.getPopular(_id, 1));

    test('returns the three novels, in order', () {
      expect(popular, hasLength(3));
      expect(popular.first['title'], 'The Iron Vow');
      expect(popular.first['url'], _novel);
    });

    test('app.utils.cleanText collapses padded whitespace', () {
      expect(popular[1]['title'], 'Silent Winds Across Eternity');
    });

    test('app.utils.absoluteUrl resolves relative, keeps absolute', () {
      expect(
        popular[0]['coverUrl'],
        'https://example-novels.test/img/iron-vow.jpg',
      );
      expect(
        popular[2]['coverUrl'],
        'https://cdn.example-novels.test/img/last-sage.jpg',
      );
    });
  });

  test('getLatest', () async {
    final latest = await service.getLatest(_id, 1);
    expect(latest, hasLength(2));
    expect(latest.first['title'], 'The Last Sage');
  });

  test('search', () async {
    final results = await service.search(_id, 'iron', 1);
    expect(results, hasLength(1));
    expect(results.first['title'], 'The Iron Vow');
  });

  group('getNovelDetails', () {
    late Map<String, dynamic> details;
    setUpAll(() async => details = await service.getNovelDetails(_id, _novel));

    test('reads the fields, genres and chapters', () {
      expect(details['title'], 'The Iron Vow');
      expect(details['author'], 'A. Solitary Pen');
      expect(details['status'], 'ongoing');
      expect(details['genres'], hasLength(3));
      expect(details['chapters'], hasLength(3));
    });

    test('app.utils.parseDate gives ISO dates', () {
      final first = (details['chapters'] as List).first as Map;
      expect(first['dateUpload'], startsWith('2024-01-15'));
    });
  });

  test('getChapter drops whitespace-only paragraphs', () async {
    final chapter = await service.getChapter(_id, '$_novel/chapter-1');
    final paragraphs = chapter['paragraphs'] as List;
    // chapter.html has six <p>, one of them only spaces.
    expect(paragraphs, hasLength(5));
    expect(paragraphs.first, startsWith('The hammer fell'));
    expect(paragraphs.every((p) => (p as String).trim().isNotEmpty), isTrue);
  });

  test('the settings schema is read by running the plugin', () async {
    final schema = await extractSettingsSchema(
      File(p.join(_fixtures().path, 'plugin.js')).readAsStringSync(),
    );
    expect(
      {for (final s in schema) s.key: s.type},
      {
        'preferred_mirror': SettingType.select,
        'show_drafts': SettingType.boolean,
        'username': SettingType.text,
        'password': SettingType.password,
        'min_chapter_count': SettingType.integer,
      },
    );
  });

  test('a plugin that is not installed throws PluginException', () {
    expect(
      service.getPopular('does_not_exist', 1),
      throwsA(isA<PluginException>()),
    );
  });
}
