// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Images through the SSRF guard.
//
// Covers, chapter images and plugin icons not on disk yet used to download
// through the image cache's own HTTP client, which never ran the guard: a
// plugin that named a LAN address as a cover made the app request it. The
// image caches now download with `GuardedImageFileService`, which goes
// through `guardedFetch`. These pin what it refuses, what it hands back to
// the cache, and which hosts each of the two caches trusts.
//
// Fake Dio and fake DNS: no socket, no real lookup.

import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:novel/core/database/database.dart';
import 'package:novel/core/network/guarded_fetch.dart';
import 'package:novel/core/network/guarded_image_cache.dart';
import 'package:novel/core/network/network_providers.dart';
import 'package:novel/core/network/url_guard.dart';
import 'package:novel/features/plugin_repos/data/plugin_icon_image_cache.dart';
import 'package:novel/features/plugin_repos/data/plugin_repo_providers.dart';

/// A Dio that answers from [routes] and records what it was asked.
class _FakeServer {
  final requests = <RequestOptions>[];
  final routes = <String, Response<dynamic> Function(RequestOptions)>{};

  Dio get dio => Dio()
    ..interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          requests.add(options);
          final route = routes[options.uri.toString()];
          handler.resolve(
            route?.call(options) ??
                Response(requestOptions: options, statusCode: 404),
          );
        },
      ),
    );
}

Response<dynamic> _png(
  RequestOptions o, {
  int status = 200,
  Map<String, List<String>> headers = const {},
}) => Response(
  requestOptions: o,
  statusCode: status,
  data: status == 200 ? [137, 80, 78, 71] : const <int>[],
  headers: Headers.fromMap({
    'content-type': ['image/png'],
    ...headers,
  }),
);

void main() {
  late Future<List<InternetAddress>> Function(String) realLookup;
  late _FakeServer server;

  setUp(() {
    realLookup = hostLookup;
    server = _FakeServer();
    hostLookup = (host) async => switch (host) {
      'covers.example.com' => [InternetAddress('93.184.216.34')],
      'inside.example.com' => [InternetAddress('192.168.1.1')],
      _ => throw SocketException('no such host: $host'),
    };
  });
  tearDown(() => hostLookup = realLookup);

  GuardedImageFileService service({Set<String> trusted = const {}}) =>
      GuardedImageFileService(
        () async => server.dio,
        trustedHosts: () => trusted,
      );

  group('what the cache gets back', () {
    test('the image, its type, lifetime and ETag', () async {
      server.routes['https://covers.example.com/a.png'] = (o) => _png(
        o,
        headers: {
          'cache-control': ['max-age=60'],
          'etag': ['"v1"'],
        },
      );

      final before = DateTime.now();
      final r = await service().get('https://covers.example.com/a.png');

      expect(r.statusCode, 200);
      expect(await r.content.expand((b) => b).toList(), [137, 80, 78, 71]);
      expect(r.contentLength, 4);
      expect(r.fileExtension, '.png');
      expect(r.eTag, '"v1"');
      expect(
        r.validTill.difference(before).inSeconds,
        inInclusiveRange(59, 61),
      );
    });

    test("the cache's own headers reach the request", () async {
      server.routes['https://covers.example.com/a.png'] = (o) => _png(o);
      await service().get(
        'https://covers.example.com/a.png',
        headers: {'If-None-Match': '"v1"'},
      );
      expect(server.requests.single.headers['If-None-Match'], '"v1"');
    });

    test('a 304 or a 404 is handed back, not thrown', () async {
      // The cache decides what a status means: 304 keeps its copy, 404
      // fails the load. A throw would make a revalidated image broken.
      server.routes['https://covers.example.com/same.png'] = (o) =>
          _png(o, status: 304);
      expect(
        (await service().get('https://covers.example.com/same.png')).statusCode,
        304,
      );
      expect(
        (await service().get('https://covers.example.com/gone.png')).statusCode,
        404,
      );
    });
  });

  group('what it refuses', () {
    test('a LAN address written into the URL — before any request', () async {
      await expectLater(
        service().get('http://192.168.1.1/admin/reboot.png'),
        throwsA(isA<BlockedRedirectException>()),
      );
      expect(server.requests, isEmpty);
    });

    test('a name that resolves into the LAN', () async {
      await expectLater(
        service().get('https://inside.example.com/x.png'),
        throwsA(isA<BlockedRedirectException>()),
      );
      expect(server.requests, isEmpty);
    });

    test('a public image that redirects into the LAN', () async {
      server.routes['https://covers.example.com/bounce.png'] = (o) => Response(
        requestOptions: o,
        statusCode: 302,
        headers: Headers.fromMap({
          'location': ['http://127.0.0.1:8080/secret.png'],
        }),
      );
      await expectLater(
        service().get('https://covers.example.com/bounce.png'),
        throwsA(isA<BlockedRedirectException>()),
      );
      expect(server.requests, hasLength(1), reason: 'the hop was followed');
    });

    test('a LAN host is allowed only when it is trusted', () async {
      const icon = 'http://192.168.1.10:8080/icons/a.png';
      server.routes[icon] = (o) => _png(o);

      await expectLater(
        service().get(icon),
        throwsA(isA<BlockedRedirectException>()),
      );
      final r = await service(trusted: {'192.168.1.10'}).get(icon);
      expect(r.statusCode, 200);
    });
  });

  // Which hosts each cache trusts: content (covers, chapter images) trusts
  // none; plugin icons trust the hosts of the user's own repositories,
  // following the list as it changes.
  group('the two caches', () {
    const lanRepo = 'http://192.168.1.10:8080/index.min.json';
    const lanIcon = 'http://192.168.1.10:8080/icons/a.png';

    PluginRepoEntity repo(String url) =>
        PluginRepoEntity(id: 1, url: url, enabled: true);

    test('icons from the user\'s own LAN repository load; the same URL '
        'as a cover does not', () async {
      server.routes[lanIcon] = (o) => _png(o);
      final container = ProviderContainer(
        overrides: [
          dioProvider.overrideWith((ref) async => server.dio),
          pluginReposStreamProvider.overrideWith(
            (ref) => Stream.value([repo(lanRepo)]),
          ),
        ],
      );
      addTearDown(container.dispose);
      container.listen(pluginIconFileServiceProvider, (_, _) {});
      await container.read(pluginReposStreamProvider.future);

      final asIcon = await container
          .read(pluginIconFileServiceProvider)
          .get(lanIcon);
      expect(asIcon.statusCode, 200);

      await expectLater(
        container.read(contentImageFileServiceProvider).get(lanIcon),
        throwsA(isA<BlockedRedirectException>()),
      );
    });

    test('removing the repository takes its host\'s trust with it', () async {
      server.routes[lanIcon] = (o) => _png(o);
      final repos = StreamController<List<PluginRepoEntity>>();
      addTearDown(repos.close);
      final container = ProviderContainer(
        overrides: [
          dioProvider.overrideWith((ref) async => server.dio),
          pluginReposStreamProvider.overrideWith((ref) => repos.stream),
        ],
      );
      addTearDown(container.dispose);
      container.listen(pluginIconFileServiceProvider, (_, _) {});
      final icons = container.read(pluginIconFileServiceProvider);

      repos.add([repo(lanRepo)]);
      await container.read(pluginReposStreamProvider.future);
      expect((await icons.get(lanIcon)).statusCode, 200);

      repos.add(const []);
      await Future<void>.delayed(Duration.zero);
      await expectLater(
        icons.get(lanIcon),
        throwsA(isA<BlockedRedirectException>()),
      );
    });
  });
}
