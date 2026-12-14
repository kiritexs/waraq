// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Which repo URLs get the SSRF guard, and which deliberately do not.
//
// The distinction is who chose the string:
//
//   The repo URL is typed BY THE USER. Self-hosting a manifest on a LAN
//   address is a legitimate thing to do, and the guard's private-host
//   rule exists to stop third-party JS reaching the LAN — a different
//   situation. It is not guarded, on purpose.
//
//   `codeUrl` comes out of the MANIFEST. Whoever controls a repo
//   controls it, so it is exactly the untrusted-string case the guard
//   was written for: no `file:`, no loopback or link-local, redirects
//   re-checked per hop.
//
// Getting this backwards in either direction is a bug: guard the repo
// URL and you break self-hosting; leave codeUrl open and a repo can
// point the app at 169.254.169.254.

import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:novel/core/database/database.dart';
import 'package:novel/core/network/url_guard.dart';
import 'package:novel/core/plugins/plugin_installer.dart';
import 'package:novel/features/plugin_repos/data/plugin_repo_service.dart';

/// Records what was asked for and answers from a script.
class _RecordingAdapter implements HttpClientAdapter {
  _RecordingAdapter(this.bodies);

  final Map<String, String> bodies;
  final List<String> requested = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final url = options.uri.toString();
    requested.add(url);
    final body = bodies[url];
    if (body == null) {
      return ResponseBody.fromString('', 404);
    }
    return ResponseBody.fromString(
      body,
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  late AppDatabase db;

  setUp(() => db = AppDatabase.forTesting(NativeDatabase.memory()));
  tearDown(() => db.close());

  PluginRepoService build(_RecordingAdapter adapter) {
    final dio = Dio()..httpClientAdapter = adapter;
    return PluginRepoService(db: db, dio: dio, installer: PluginInstaller(db));
  }

  test('a manifest-supplied codeUrl pointing at loopback is refused', () async {
    // The SSRF case. A repo that sets codeUrl to a local address must
    // not get the app to fetch it.
    const repo = 'https://repo.test/index.min.json';
    final adapter = _RecordingAdapter({
      repo:
          '{"name":"R","plugins":[{"id":"p","name":"P","version":"1.0.0",'
          '"language":"en","codeUrl":"http://127.0.0.1:8080/evil.js",'
          '"checksum":"abc"}]}',
    });
    final service = build(adapter);
    await service.addRepo(repo);
    final available = await service.listAvailable();
    expect(available, hasLength(1));

    await expectLater(
      service.installFromAvailable(available.single),
      throwsA(anything),
    );
    expect(
      adapter.requested,
      isNot(contains(contains('127.0.0.1'))),
      reason: 'the app actually issued the loopback request',
    );
  });

  test('link-local metadata addresses are refused too', () async {
    const repo = 'https://repo.test/index.min.json';
    final adapter = _RecordingAdapter({
      repo:
          '{"name":"R","plugins":[{"id":"p","name":"P","version":"1.0.0",'
          '"language":"en","codeUrl":"http://169.254.169.254/latest/meta",'
          '"checksum":"abc"}]}',
    });
    final service = build(adapter);
    await service.addRepo(repo);
    final available = await service.listAvailable();

    await expectLater(
      service.installFromAvailable(available.single),
      throwsA(anything),
    );
    expect(adapter.requested, isNot(contains(contains('169.254'))));
  });

  test('a non-http codeUrl scheme is refused', () async {
    expect(pluginUrlRejectionReason('file:///etc/passwd'), isNotNull);
    expect(pluginUrlRejectionReason('data:text/plain,x'), isNotNull);
  });

  test('a LAN repo URL the user typed is still allowed', () async {
    // The other direction. Guarding this would break self-hosting, which
    // is a legitimate use of a decentralised plugin model.
    const repo = 'http://192.168.1.50:8080/index.min.json';
    final adapter = _RecordingAdapter({repo: '{"name":"Home","plugins":[]}'});
    final service = build(adapter);

    await service.addRepo(repo);
    expect(
      adapter.requested,
      contains(repo),
      reason: 'a user-hosted LAN repo must still be reachable',
    );
  });

  test('a self-hosted repo can install its OWN plugin', () async {
    // The half that was missing, and the incoherence it caused: the
    // manifest on a LAN address was fetched (unguarded, deliberately)
    // while `plugin.js` beside it — relative, so the same host — was
    // refused. The repo could be added and browsed and nothing in it
    // could ever be installed.
    //
    // The user typed this host, which is what makes it trusted. Nothing
    // about the manifest's CONTENT earns it.
    const host = 'http://192.168.1.50:8080';
    const repo = '$host/index.min.json';
    const js = 'module.exports = { id: "home" };';
    final adapter = _RecordingAdapter({
      repo:
          '{"repo":{"name":"Home"},"plugins":[{"id":"home","name":"Home",'
          '"version":"1.0.0","language":"en","codeUrl":"plugin.js"}]}',
      '$host/plugin.js': js,
    });
    final service = build(adapter);
    await service.addRepo(repo);
    final available = await service.listAvailable();
    expect(available, hasLength(1));

    await service.installFromAvailable(available.single);
    final installed = await db.select(db.plugins).get();
    expect(
      installed.single.jsCode,
      js,
      reason: 'a self-hosted repo still could not install anything',
    );
  });

  test(
    'trusting the repo host does NOT open a different private address',
    () async {
      // The security boundary. A repo on a LAN address is trusted for
      // ITS host and nothing else — it must not become a way to reach
      // the metadata endpoint or anything else behind the user.
      const host = 'http://192.168.1.50:8080';
      const repo = '$host/index.min.json';
      final adapter = _RecordingAdapter({
        repo:
            '{"repo":{"name":"Home"},"plugins":[{"id":"p","name":"P",'
            '"version":"1.0.0","language":"en",'
            '"codeUrl":"http://169.254.169.254/latest/meta"}]}',
      });
      final service = build(adapter);
      await service.addRepo(repo);
      final available = await service.listAvailable();

      await expectLater(
        service.installFromAvailable(available.single),
        throwsA(anything),
      );
      expect(
        adapter.requested,
        isNot(contains(contains('169.254'))),
        reason: 'a trusted repo host became a route to the metadata IP',
      );
    },
  );

  test('a trusted host does not exempt the SCHEME rule', () async {
    // Typing a URL vouches for a HOST. It never vouches for `file:`.
    expect(
      pluginUrlRejectionReason(
        'file://192.168.1.50/etc/passwd',
        trustedHosts: {'192.168.1.50'},
      ),
      isNotNull,
    );
    expect(
      pluginUrlRejectionReason(
        'ftp://192.168.1.50/x',
        trustedHosts: {'192.168.1.50'},
      ),
      isNotNull,
    );
  });

  test('the exemption is per-host, not a global off switch', () async {
    expect(
      pluginUrlRejectionReason(
        'http://192.168.1.50/x',
        trustedHosts: {'192.168.1.50'},
      ),
      isNull,
    );
    expect(
      pluginUrlRejectionReason(
        'http://127.0.0.1/x',
        trustedHosts: {'192.168.1.50'},
      ),
      isNotNull,
      reason: 'trusting one host waved through another',
    );
    expect(
      pluginUrlRejectionReason('http://192.168.1.50/x'),
      isNotNull,
      reason: 'the host was allowed without anyone trusting it',
    );
  });
}
