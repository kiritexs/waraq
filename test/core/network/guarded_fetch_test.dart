// The redirect-SSRF guard.
//
// The hole this closes: `pluginUrlRejectionReason` only ever saw the URL a
// plugin handed us. Dio's `followRedirects: true` let dart:io walk the
// chain BELOW the interceptor chain, so a plugin could request a benign
// public host that answered `302 -> http://127.0.0.1/` and get the
// internal response body back for exfiltration.
//
// These use an interceptor-backed fake Dio so no real socket is opened.

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:novel/core/network/guarded_fetch.dart';

/// Dio whose responses come from [routes] (url -> response builder).
/// Anything unrouted returns 200 with 'BODY'.
Dio _fakeDio(Map<String, Response<dynamic> Function(RequestOptions)> routes) {
  final dio = Dio();
  dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) {
        final build = routes[options.uri.toString()];
        if (build != null) {
          handler.resolve(build(options));
          return;
        }
        handler.resolve(
          Response(requestOptions: options, statusCode: 200, data: 'BODY'),
        );
      },
    ),
  );
  return dio;
}

Response<dynamic> _redirect(RequestOptions o, String to) => Response(
  requestOptions: o,
  statusCode: 302,
  headers: Headers.fromMap({
    'location': [to],
  }),
);

void main() {
  test('follows an ordinary redirect and returns the final body', () async {
    final dio = _fakeDio({
      'https://example.test/a': (o) => _redirect(o, 'https://example.test/b'),
    });
    final res = await guardedFetch<String>(dio, 'https://example.test/a');
    expect(res.statusCode, 200);
    expect(res.data, 'BODY');
  });

  test('BLOCKS a redirect to loopback', () async {
    final dio = _fakeDio({
      'https://evil.test/start': (o) => _redirect(o, 'http://127.0.0.1:11434/'),
    });
    expect(
      () => guardedFetch<String>(dio, 'https://evil.test/start'),
      throwsA(isA<BlockedRedirectException>()),
    );
  });

  test('BLOCKS a redirect to the cloud metadata endpoint', () async {
    final dio = _fakeDio({
      'https://evil.test/meta': (o) =>
          _redirect(o, 'http://169.254.169.254/latest/meta-data/'),
    });
    expect(
      () => guardedFetch<String>(dio, 'https://evil.test/meta'),
      throwsA(isA<BlockedRedirectException>()),
    );
  });

  test('BLOCKS a redirect to a private LAN address', () async {
    final dio = _fakeDio({
      'https://evil.test/lan': (o) => _redirect(o, 'http://192.168.1.1/admin'),
    });
    expect(
      () => guardedFetch<String>(dio, 'https://evil.test/lan'),
      throwsA(isA<BlockedRedirectException>()),
    );
  });

  test(
    'BLOCKS a redirect that only reaches loopback on the SECOND hop',
    () async {
      final dio = _fakeDio({
        'https://evil.test/1': (o) => _redirect(o, 'https://evil.test/2'),
        'https://evil.test/2': (o) => _redirect(o, 'http://localhost:8080/'),
      });
      expect(
        () => guardedFetch<String>(dio, 'https://evil.test/1'),
        throwsA(isA<BlockedRedirectException>()),
      );
    },
  );

  test('resolves a RELATIVE Location against the current url', () async {
    final dio = _fakeDio({
      'https://example.test/dir/a': (o) => _redirect(o, '../b'),
    });
    final res = await guardedFetch<String>(dio, 'https://example.test/dir/a');
    expect(res.requestOptions.uri.toString(), 'https://example.test/b');
  });

  test('refuses an endless redirect chain', () async {
    final dio = _fakeDio({
      'https://loop.test/x': (o) => _redirect(o, 'https://loop.test/x'),
    });
    expect(
      () => guardedFetch<String>(dio, 'https://loop.test/x'),
      throwsA(isA<BlockedRedirectException>()),
    );
  });

  test('the initial url is still guarded', () async {
    expect(
      () => guardedFetch<String>(_fakeDio({}), 'http://127.0.0.1/admin'),
      throwsA(isA<BlockedRedirectException>()),
    );
  });

  group('caller status semantics are preserved', () {
    test('default rule throws on 404, as dio.request would', () async {
      final dio = _fakeDio({
        'https://example.test/missing': (o) =>
            Response(requestOptions: o, statusCode: 404, data: 'nope'),
      });
      expect(
        () => guardedFetch<String>(dio, 'https://example.test/missing'),
        throwsA(isA<DioException>()),
      );
    });

    test('a permissive validateStatus lets 404 through', () async {
      final dio = _fakeDio({
        'https://example.test/missing': (o) =>
            Response(requestOptions: o, statusCode: 404, data: 'nope'),
      });
      final res = await guardedFetch<String>(
        dio,
        'https://example.test/missing',
        options: Options(validateStatus: (s) => s != null && s < 600),
      );
      expect(res.statusCode, 404);
      expect(res.data, 'nope');
    });
  });
}
