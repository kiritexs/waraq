// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Phase 2.8 spike — end-to-end plugin pipeline.
//
// Wires the whole chain together against the bundled test plugin and
// fixture HTMLs in `test/fixtures/test_plugin/`:
//
//   PluginInstaller  →  AppDatabase (in-memory Drift)
//   PluginService    →  JsRuntime  →  flutter_qjs  →  app.* host API
//   app.request      →  Dio (with FixtureInterceptor short-circuiting
//                          example-novels.test URLs to bundled HTML)
//
// Run with:
//   flutter run -d windows -t lib/spike/06_plugin_pipeline.dart
//   flutter run -d <android-id> -t lib/spike/06_plugin_pipeline.dart
//
// On launch, auto-runs each plugin method against fixtures and prints
// pass/fail to stdout + the UI. Will be deleted before v1 along with
// the rest of `lib/spike/`.

import 'dart:async';

import 'package:cookie_jar/cookie_jar.dart';
import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart' show rootBundle;

import 'package:novel/core/database/database.dart';
import 'package:novel/core/network/app_dio.dart';
import 'package:novel/core/plugins/plugin_installer.dart';
import 'package:novel/core/plugins/plugin_service.dart';
import 'package:novel/core/plugins/plugin_settings_service.dart';

void main() => runApp(const SpikeApp());

class SpikeApp extends StatelessWidget {
  const SpikeApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      title: 'Phase 2.8 — Plugin pipeline',
      home: SpikeHome(),
    );
  }
}

class SpikeHome extends StatefulWidget {
  const SpikeHome({super.key});

  @override
  State<SpikeHome> createState() => _SpikeHomeState();
}

class _SpikeHomeState extends State<SpikeHome> {
  final List<String> _log = [];
  bool _running = false;

  void _print(String line) {
    // ignore: avoid_print
    print('[spike] $line');
    if (mounted) setState(() => _log.add(line));
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _runTests());
  }

  Future<void> _runTests() async {
    if (_running) return;
    setState(() {
      _running = true;
      _log.clear();
    });
    _print('--- Phase 2.8 starting ---');

    var passed = 0;
    var failed = 0;

    AppDatabase? db;
    try {
      // 1. Load fixtures from bundled assets.
      _print('Loading fixtures…');
      final pluginJs = await rootBundle.loadString(
        'test/fixtures/test_plugin/plugin.js',
      );
      final popularHtml = await rootBundle.loadString(
        'test/fixtures/test_plugin/popular.html',
      );
      final latestHtml = await rootBundle.loadString(
        'test/fixtures/test_plugin/latest.html',
      );
      final searchHtml = await rootBundle.loadString(
        'test/fixtures/test_plugin/search.html',
      );
      final novelHtml = await rootBundle.loadString(
        'test/fixtures/test_plugin/novel.html',
      );
      final chapterHtml = await rootBundle.loadString(
        'test/fixtures/test_plugin/chapter.html',
      );
      _print('OK fixtures loaded (${pluginJs.length} chars of JS)');
      passed++;

      // 2. In-memory DB.
      db = AppDatabase.forTesting(NativeDatabase.memory());
      _print('OK in-memory AppDatabase created');
      passed++;

      // 3. Install the plugin via PluginInstaller.
      final installer = PluginInstaller(db);
      await installer.install(
        id: 'test_source',
        name: 'Test Source',
        language: 'en',
        version: '1.0.0',
        repoUrl: 'https://example-novels.test/repo',
        jsCode: pluginJs,
      );
      final installed = await installer.get('test_source');
      if (installed != null && installed.id == 'test_source') {
        _print('OK plugin installed (id=${installed.id})');
        passed++;
      } else {
        _print('FAIL plugin install did not persist');
        failed++;
      }

      // 4. Build a mock Dio with FixtureInterceptor short-circuiting
      //    requests to example-novels.test.
      final dio = buildAppDio(cookieJar: CookieJar());
      dio.interceptors.insert(
        0,
        _FixtureInterceptor({
          RegExp(r'/popular'): popularHtml,
          RegExp(r'/latest'): latestHtml,
          RegExp(r'/search'): searchHtml,
          RegExp(r'/novel/the-iron-vow/chapter-'): chapterHtml,
          RegExp(r'/novel/the-iron-vow$'): novelHtml,
        }),
      );
      _print('OK mock Dio wired (FixtureInterceptor)');
      passed++;

      // 5. Spin up PluginService. Phase 5b added `settingsService` —
      //    the plugin pre-loads its `module.exports.settings` schema
      //    + persisted overrides into `globalThis.__appSettings` at
      //    invocation time so `app.settings.get(key)` is sync.
      final svc = PluginService(
        db: db,
        dio: dio,
        settingsService: PluginSettingsService(db),
      );
      _print('OK PluginService created');
      passed++;

      // 6. Test getPopular.
      final popular = await svc.getPopular('test_source', 1);
      if (popular.length == 3 &&
          popular.first['title'] == 'The Iron Vow' &&
          popular.first['url'] ==
              'https://example-novels.test/novel/the-iron-vow') {
        _print(
          'OK getPopular returned ${popular.length} items '
          '(first: "${popular.first['title']}")',
        );
        passed++;
      } else {
        _print(
          'FAIL getPopular: ${popular.length} items, first=${popular.first}',
        );
        failed++;
      }

      // 7. Test cleanText handled the whitespace-padded title.
      final secondTitle = popular[1]['title'] as String;
      if (secondTitle == 'Silent Winds Across Eternity') {
        _print('OK cleanText collapsed whitespace correctly');
        passed++;
      } else {
        _print('FAIL whitespace cleanup: "$secondTitle"');
        failed++;
      }

      // 8. Test absoluteUrl handled both relative and absolute covers.
      final coverRelative = popular[0]['coverUrl'] as String?;
      final coverAbsolute = popular[2]['coverUrl'] as String?;
      if (coverRelative == 'https://example-novels.test/img/iron-vow.jpg' &&
          coverAbsolute ==
              'https://cdn.example-novels.test/img/last-sage.jpg') {
        _print('OK absoluteUrl resolved relative + preserved absolute');
        passed++;
      } else {
        _print(
          'FAIL coverUrl resolution: rel=$coverRelative abs=$coverAbsolute',
        );
        failed++;
      }

      // 9. Test getLatest.
      final latest = await svc.getLatest('test_source', 1);
      if (latest.length == 2 && latest.first['title'] == 'The Last Sage') {
        _print('OK getLatest: ${latest.length} items');
        passed++;
      } else {
        _print('FAIL getLatest: ${latest.length} items');
        failed++;
      }

      // 10. Test search.
      final results = await svc.search('test_source', 'iron', 1);
      if (results.length == 1 && results.first['title'] == 'The Iron Vow') {
        _print('OK search "iron": 1 match');
        passed++;
      } else {
        _print('FAIL search returned ${results.length}');
        failed++;
      }

      // 11. Test getNovelDetails.
      final details = await svc.getNovelDetails(
        'test_source',
        'https://example-novels.test/novel/the-iron-vow',
      );
      final hasFields =
          details['title'] == 'The Iron Vow' &&
          details['author'] == 'A. Solitary Pen' &&
          details['status'] == 'ongoing' &&
          (details['genres'] as List).length == 3 &&
          (details['chapters'] as List).length == 3;
      if (hasFields) {
        _print(
          'OK getNovelDetails: ${(details['chapters'] as List).length} chapters, '
          'genres=${details['genres']}',
        );
        passed++;
      } else {
        _print('FAIL getNovelDetails: $details');
        failed++;
      }

      // 12. Test parseDate worked on the chapter dates.
      final chapters = details['chapters'] as List;
      final firstDate = chapters[0]['dateUpload'];
      if (firstDate is String && firstDate.startsWith('2024-01-15')) {
        _print('OK parseDate produced ISO string: $firstDate');
        passed++;
      } else {
        _print('FAIL parseDate: $firstDate (${firstDate.runtimeType})');
        failed++;
      }

      // 13. Test getChapter (whitespace-only paragraph should be filtered).
      final chapter = await svc.getChapter(
        'test_source',
        'https://example-novels.test/novel/the-iron-vow/chapter-1',
      );
      final paragraphs = chapter['paragraphs'] as List;
      if (paragraphs.length == 4 &&
          (paragraphs.first as String).startsWith('The hammer fell')) {
        _print(
          'OK getChapter: ${paragraphs.length} paragraphs (whitespace-only filtered)',
        );
        passed++;
      } else {
        _print('FAIL getChapter: ${paragraphs.length} paragraphs');
        failed++;
      }

      // 14. Test invocation against missing plugin.
      try {
        await svc.getPopular('does_not_exist', 1);
        _print('FAIL missing plugin did not throw');
        failed++;
      } on PluginException {
        _print('OK missing plugin throws PluginException');
        passed++;
      }
    } catch (e, st) {
      _print('FATAL $e');
      _print(st.toString().split('\n').take(8).join('\n'));
      failed++;
    } finally {
      try {
        await db?.close();
      } catch (_) {}

      _print('');
      _print('=== Phase 2.8 RESULT: $passed passed, $failed failed ===');

      if (mounted) setState(() => _running = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Phase 2.8 — Plugin pipeline'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Re-run',
            onPressed: _running ? null : _runTests,
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: SingleChildScrollView(
          child: SelectableText(
            _log.join('\n'),
            style: const TextStyle(
              fontFamily: 'monospace',
              fontSize: 13,
              height: 1.5,
            ),
          ),
        ),
      ),
    );
  }
}

/// Dio interceptor that short-circuits requests matching one of the
/// regex patterns to a bundled fixture string. Falls through to the
/// real network if no pattern matches (which shouldn't happen in this
/// spike, but means the spike fails loudly rather than silently).
class _FixtureInterceptor extends Interceptor {
  _FixtureInterceptor(this._fixtures);

  final Map<RegExp, String> _fixtures;

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    final url = options.uri.toString();
    for (final entry in _fixtures.entries) {
      if (entry.key.hasMatch(url)) {
        handler.resolve(
          Response<String>(
            requestOptions: options,
            statusCode: 200,
            data: entry.value,
            headers: Headers.fromMap({
              'content-type': ['text/html; charset=utf-8'],
            }),
          ),
        );
        return;
      }
    }
    handler.next(options);
  }
}
