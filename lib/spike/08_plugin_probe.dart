// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Live probe for community plugins — runs a plugin's every method against
// the REAL site through the app's real stack: PluginInstaller (trust),
// PluginService → worker isolate → QuickJS → app.* host API → Dio.
//
// A Node imitation of the host API would miss exactly what bites ports:
// QuickJS quirks (no `URL`, no `evaluateAsync`), the HTML parser the app
// actually ships, the SSRF guard, the slice timeout.
//
// Build once, then re-run the exe with different plugins — the config is
// read from the ENVIRONMENT, so no rebuild per plugin:
//
//   flutter build windows --debug -t lib/spike/08_plugin_probe.dart
//   set PROBE_PLUGINS=C:\path\to\plugins\royalroad.js;...
//   set PROBE_QUERY=sword          (optional, default "the")
//   set PROBE_OUT=C:\tmp\probe.txt (optional; always printed too)
//   set PROBE_FORBID=stolen|amazon (optional regex, case-insensitive: a
//                                   chapter whose text matches is flagged)
//   build\windows\x64\runner\Debug\waraq.exe
//
// The process may crash as it exits, after the report is written —
// harmless, the report is complete. Rebuild without `-t` afterwards to get
// the app back in that folder.
//
// Deleted with the rest of `lib/spike/` before v1.

import 'dart:async';
import 'dart:io';

import 'package:cookie_jar/cookie_jar.dart';
import 'package:drift/native.dart';
import 'package:material_ui/material_ui.dart';

import 'package:novel/core/database/database.dart';
import 'package:novel/core/network/app_dio.dart';
import 'package:novel/core/plugins/plugin_installer.dart';
import 'package:novel/core/plugins/plugin_service.dart';
import 'package:novel/core/plugins/plugin_settings_service.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    const MaterialApp(
      home: Scaffold(body: Center(child: Text('probe'))),
    ),
  );
  unawaited(_probeAll());
}

final StringBuffer _out = StringBuffer();

void _line(String s) {
  // ignore: avoid_print
  print(s);
  _out.writeln(s);
}

String _clip(Object? v, [int n = 90]) {
  final s = '$v'.replaceAll(RegExp(r'\s+'), ' ');
  return s.length <= n ? s : '${s.substring(0, n)}…';
}

Future<T?> _timed<T>(String label, Future<T> Function() f) async {
  final sw = Stopwatch()..start();
  try {
    final r = await f();
    _line('  $label: OK in ${sw.elapsedMilliseconds} ms');
    return r;
  } catch (e) {
    _line('  $label: FAIL in ${sw.elapsedMilliseconds} ms — ${_clip(e, 300)}');
    return null;
  }
}

Future<void> _probeAll() async {
  final env = Platform.environment;
  final paths = (env['PROBE_PLUGINS'] ?? '')
      .split(';')
      .map((p) => p.trim())
      .where((p) => p.isNotEmpty)
      .toList();
  final query = env['PROBE_QUERY'] ?? 'the';
  if (paths.isEmpty) {
    _line('PROBE_PLUGINS is empty — nothing to probe.');
  }
  for (final path in paths) {
    try {
      await _probe(path, query);
    } catch (e, st) {
      _line('  PROBE CRASHED: $e\n$st');
    }
    _line('');
  }
  final outPath = env['PROBE_OUT'];
  if (outPath != null && outPath.isNotEmpty) {
    await File(outPath).writeAsString(_out.toString());
  }
  exit(0);
}

Future<void> _probe(String path, String query) async {
  final js = await File(path).readAsString();
  final id =
      RegExp(r'''id:\s*['"]([^'"]+)['"]''').firstMatch(js)?.group(1) ??
      File(path).uri.pathSegments.last.replaceAll('.js', '');
  _line('=== $id  ($path)');

  final db = AppDatabase.forTesting(NativeDatabase.memory());
  final installer = PluginInstaller(db);
  await installer.install(
    id: id,
    name: id,
    language: 'en',
    version: '0.0.0',
    repoUrl: 'local-probe',
    jsCode: js,
  );
  final svc = PluginService(
    db: db,
    dio: buildAppDio(cookieJar: CookieJar()),
    settingsService: PluginSettingsService(db),
  );

  try {
    final popular = await _timed('getPopular(1)', () => svc.getPopular(id, 1));
    _list(popular);
    final popular2 = await _timed('getPopular(2)', () => svc.getPopular(id, 2));
    if (popular != null && popular2 != null && popular.isNotEmpty) {
      final overlap = popular2.where(
        (n) => popular.any((m) => m['url'] == n['url']),
      );
      _line('    page 2: ${popular2.length} items, ${overlap.length} repeated');
    }
    _list(await _timed('getLatest(1)', () => svc.getLatest(id, 1)));
    _list(await _timed('search("$query")', () => svc.search(id, query, 1)));

    final first = (popular ?? const []).cast<Map>().firstOrNull;
    if (first == null) return;
    final details = await _timed(
      'getNovelDetails(${_clip(first['url'], 70)})',
      () => svc.getNovelDetails(id, first['url'] as String),
    );
    if (details == null) return;
    final chapters = (details['chapters'] as List?) ?? const [];
    _line('    title: ${_clip(details['title'])}');
    _line(
      '    author: ${_clip(details['author'])}  status: ${details['status']}',
    );
    _line('    genres: ${_clip(details['genres'])}');
    _line('    cover: ${_clip(details['coverUrl'])}');
    _line('    description: ${_clip(details['description'], 120)}');
    _line('    chapters: ${chapters.length}');
    if (chapters.isEmpty) return;
    final c0 = chapters.first as Map;
    final cN = chapters.last as Map;
    _line(
      '    first: ${_clip(c0['name'], 60)}  #${c0['chapterNumber']}  ${_clip(c0['url'], 80)}',
    );
    _line(
      '    last:  ${_clip(cN['name'], 60)}  #${cN['chapterNumber']}  ${_clip(cN['url'], 80)}',
    );
    for (final c in [c0, if (chapters.length > 1) cN]) {
      final body = await _timed(
        'getChapter(${_clip(c['name'], 40)})',
        () => svc.getChapter(id, c['url'] as String),
      );
      if (body == null) continue;
      final paras = (body['paragraphs'] as List?) ?? const [];
      final html = body['html'];
      final forbid = Platform.environment['PROBE_FORBID'];
      if (forbid != null && forbid.isNotEmpty) {
        final re = RegExp(forbid, caseSensitive: false);
        final hits = [
          ...paras.map((p) => '$p'),
          if (html is String) html,
        ].where(re.hasMatch);
        _line(
          hits.isEmpty
              ? '    forbid /$forbid/: clean'
              : '    FORBID /$forbid/ MATCHED: ${_clip(hits.first, 160)}',
        );
      }
      _line(
        '    paragraphs: ${paras.length}${html is String ? '  html: ${html.length} chars' : ''}',
      );
      for (final p in paras.take(2)) {
        _line('      | ${_clip(p, 110)}');
      }
    }
  } finally {
    svc.dispose();
    await db.close();
  }
}

void _list(List<Map<String, dynamic>>? items) {
  if (items == null) return;
  _line('    ${items.length} items');
  for (final n in items.take(3)) {
    _line('      - ${_clip(n['title'], 50)}  ${_clip(n['url'], 70)}');
    _line('        cover: ${_clip(n['coverUrl'], 80)}');
  }
}
