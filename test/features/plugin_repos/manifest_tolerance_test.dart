// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// What a real repository manifest is allowed to look like.
//
// The parser required six fields as `as String` casts and a `checksum`
// on every entry, and the install verified whatever that field held.
// Together those turned ordinary manifests into dead ends:
//
//   * a repo publishing no digests could not be ADDED at all, though
//     neither Mihon nor LNReader publishes one;
//   * `"checksum": ""` is not null, so verification ran and could never
//     pass — every install died reporting a checksum mismatch, with no
//     setting, retry or repo change that could get past it;
//   * one entry missing one field threw out the whole repo, however
//     many working plugins were beside it.
//
// A digest that IS present and WRONG still aborts. That is the case the
// check exists for, and it must not be weakened by the ones above.

import 'dart:convert';

import 'package:cookie_jar/cookie_jar.dart';
import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:novel/core/database/database.dart';
import 'package:novel/core/network/app_dio.dart';
import 'package:novel/core/plugins/plugin_installer.dart';
import 'package:novel/features/plugin_repos/data/plugin_repo_service.dart';

class _Stub extends Interceptor {
  _Stub(this.responses);
  final Map<String, String> responses;

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    final body = responses[options.uri.toString()];
    if (body == null) {
      handler.reject(
        DioException(
          requestOptions: options,
          message: 'No stub for ${options.uri}',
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

({AppDatabase db, PluginRepoService service}) _make(Map<String, String> stub) {
  final db = AppDatabase.forTesting(NativeDatabase.memory());
  final dio = buildAppDio(cookieJar: CookieJar());
  dio.interceptors.insert(0, _Stub(stub));
  return (
    db: db,
    service: PluginRepoService(
      db: db,
      dio: dio,
      installer: PluginInstaller(db),
    ),
  );
}

const _url = 'https://example.test/r/index.min.json';
const _code = 'https://example.test/r/plugin.js';
const _js = 'module.exports = { id: "p", name: "P" };';

String _manifest(List<Map<String, dynamic>> plugins) =>
    jsonEncode({
      'repo': {'name': 'R'},
      'plugins': plugins,
    });

Map<String, dynamic> _entry({Object? checksum = _absent, String id = 'p'}) => {
  'id': id,
  'name': 'P',
  'version': '1.0.0',
  'language': 'en',
  'codeUrl': 'plugin.js',
  if (!identical(checksum, _absent)) 'checksum': checksum,
};

const Object _absent = Object();

void main() {
  Future<void> installs(
    Object? checksum, {
    required String reason,
  }) async {
    final s = _make({
      _url: _manifest([_entry(checksum: checksum)]),
      _code: _js,
    });
    await s.service.addRepo(_url);
    final available = await s.service.listAvailable();
    expect(available, hasLength(1), reason: reason);
    await s.service.installFromAvailable(available.first);
    final installed = await s.db.select(s.db.plugins).get();
    expect(installed, hasLength(1), reason: reason);
    expect(installed.single.jsCode, _js);
    await s.db.close();
  }

  test('a manifest with NO checksum field installs', () async {
    await installs(_absent, reason: 'a repo without digests was unusable');
  });

  test('an EMPTY checksum installs instead of failing forever', () async {
    // The reported symptom: an install that reports a checksum problem
    // and cannot be made to succeed by any means available to the user.
    await installs('', reason: 'an empty checksum blocked every install');
  });

  test('a checksum that is not a sha256 digest is ignored', () async {
    // An md5, a git blob hash, a placeholder — none can ever match a
    // sha256, so enforcing it only bricks the install.
    await installs(
      'not-a-digest',
      reason: 'an unparseable digest blocked the install',
    );
    await installs(
      'd41d8cd98f00b204e9800998ecf8427e', // md5 length
      reason: 'an md5 blocked the install',
    );
  });

  test('a real sha256 that does not match still ABORTS', () async {
    // The case the check exists for. Weakening the above must not
    // weaken this.
    final s = _make({
      _url: _manifest([_entry(checksum: 'sha256:${'a' * 64}')]),
      _code: _js,
    });
    await s.service.addRepo(_url);
    final available = await s.service.listAvailable();
    await expectLater(
      s.service.installFromAvailable(available.first),
      throwsA(isA<PluginChecksumException>()),
    );
    expect(await s.db.select(s.db.plugins).get(), isEmpty);
    await s.db.close();
  });

  test('a correct sha256 still verifies and installs', () async {
    await installs(
      'sha256:${PluginRepoService.computeSha256(_js)}',
      reason: 'the happy path regressed',
    );
  });

  test('one unreadable entry does not throw out the whole repo', () async {
    final s = _make({
      _url: _manifest([
        {'id': 'broken'}, // missing name, version, language, codeUrl
        _entry(id: 'good'),
      ]),
      _code: _js,
    });
    await s.service.addRepo(_url);
    final available = await s.service.listAvailable();
    expect(
      available.map((a) => a.entry.id),
      ['good'],
      reason: 'one bad entry took the working plugins with it',
    );
    await s.db.close();
  });

  test('a manifest whose entries are ALL unreadable still adds', () async {
    // An empty Available list is a repo that offers nothing, which the
    // UI can say. A thrown exception is "this repo is invalid", which
    // is a different and wrong claim.
    final s = _make({
      _url: _manifest([
        {'id': 'a'},
        {'id': 'b'},
      ]),
    });
    await s.service.addRepo(_url);
    expect(await s.service.listAvailable(), isEmpty);
    expect(await s.db.select(s.db.pluginRepos).get(), hasLength(1));
    await s.db.close();
  });
}
