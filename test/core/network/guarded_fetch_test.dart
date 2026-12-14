// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// The redirect-SSRF guard.
//
// The hole this closes: `pluginUrlRejectionReason` only ever saw the URL a
// plugin handed us. Dio's `followRedirects: true` let dart:io walk the
// chain BELOW the interceptor chain, so a plugin could request a benign
// public host that answered `302 -> http://127.0.0.1/` and get the
// internal response body back for exfiltration.
//
// These use an interceptor-backed fake Dio so no real socket is opened.

import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:novel/core/network/guarded_fetch.dart';
import 'package:novel/core/network/url_guard.dart';
import 'package:novel/core/network/vetted_connection.dart';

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
  group('DNS', _dnsGuardTests);
  group('connection vetting', _vettingClaimTests);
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

// ── The DNS half of the guard ────────────────────────────────────────
//
// The checks above are LEXICAL: they read the URL text and parse literal
// IPs. A NAME that resolves to loopback or the LAN passed straight
// through — `127.0.0.1.nip.io`, `localtest.me`, or any name an attacker
// points at 192.168.x.x. Dio then resolved it and connected to the
// internal address. So the guard now resolves the host on every hop and
// rejects if ANY address it gets back is blocked.
//
// `hostLookup` is swapped for a fake so this never touches real DNS.
void _dnsGuardTests() {
  late Future<List<InternetAddress>> Function(String) realLookup;

  setUp(() => realLookup = hostLookup);
  tearDown(() => hostLookup = realLookup);

  void resolveTo(Map<String, List<String>> table) {
    hostLookup = (host) async {
      final ips = table[host];
      if (ips == null) throw SocketException('no such host: $host');
      return [for (final ip in ips) InternetAddress(ip)];
    };
  }

  test('BLOCKS a hostname that resolves to loopback', () async {
    resolveTo({
      'sneaky.example.com': ['127.0.0.1'],
    });
    final dio = _fakeDio({});
    await expectLater(
      guardedFetch<String>(dio, 'https://sneaky.example.com/x'),
      throwsA(isA<BlockedRedirectException>()),
    );
  });

  test('BLOCKS a hostname that resolves to the LAN', () async {
    resolveTo({
      'router.example.com': ['192.168.1.1'],
    });
    await expectLater(
      guardedFetch<String>(_fakeDio({}), 'https://router.example.com/'),
      throwsA(isA<BlockedRedirectException>()),
    );
  });

  test('BLOCKS when ANY resolved address is private, not just the first', () {
    // A name with one public and one private record: whichever the OS
    // picks at connect time is not ours to predict, so one bad address
    // is enough to refuse.
    resolveTo({
      'mixed.example.com': ['93.184.216.34', '10.0.0.5'],
    });
    expect(
      () => guardedFetch<String>(_fakeDio({}), 'https://mixed.example.com/'),
      throwsA(isA<BlockedRedirectException>()),
    );
  });

  test('BLOCKS a public start whose REDIRECT resolves to loopback', () async {
    resolveTo({
      'public.example.com': ['93.184.216.34'],
      'inside.example.com': ['127.0.0.1'],
    });
    final dio = _fakeDio({
      'https://public.example.com/a': (o) =>
          _redirect(o, 'https://inside.example.com/admin'),
    });
    await expectLater(
      guardedFetch<String>(dio, 'https://public.example.com/a'),
      throwsA(isA<BlockedRedirectException>()),
    );
  });

  test('allows a hostname that resolves to a public address', () async {
    resolveTo({
      'site.example.com': ['93.184.216.34'],
    });
    final res = await guardedFetch<String>(
      _fakeDio({}),
      'https://site.example.com/page',
    );
    expect(res.data, 'BODY');
  });

  test(
    'a TRUSTED host may resolve to the LAN — it is the user\'s own repo',
    () async {
      // Self-hosting a repo on a LAN box is legitimate; the user typed it.
      resolveTo({
        'nas.home.example.com': ['192.168.1.50'],
      });
      final res = await guardedFetch<String>(
        _fakeDio({}),
        'https://nas.home.example.com/index.json',
        trustedHosts: {'nas.home.example.com'},
      );
      expect(res.data, 'BODY');
    },
  );
}

// While a hop is in flight its host is CLAIMED for connection vetting
// (`vetted_connection.dart`), so the socket goes to an address that passed
// the guard rather than to a fresh DNS answer — the DNS-rebinding fix.
// These pin the claim's lifetime; the socket side is in
// `vetted_connection_test.dart`.
void _vettingClaimTests() {
  late Future<List<InternetAddress>> Function(String) realLookup;

  setUp(() {
    realLookup = hostLookup;
    hostLookup = (host) async => [InternetAddress('93.184.216.34')];
  });
  tearDown(() => hostLookup = realLookup);

  /// A Dio that records, per request, whether its host was claimed at the
  /// moment it would have connected.
  Dio recordingDio(
    Map<String, bool> claimed, {
    Map<String, Response<dynamic> Function(RequestOptions)> routes = const {},
    bool fail = false,
  }) {
    final dio = Dio();
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          final host = options.uri.host;
          claimed[host] = ConnectionVetting.isRequired(host);
          if (fail) {
            handler.reject(
              DioException(
                requestOptions: options,
                type: DioExceptionType.connectionError,
              ),
            );
            return;
          }
          final build = routes[options.uri.toString()];
          handler.resolve(
            build?.call(options) ??
                Response(requestOptions: options, statusCode: 200, data: 'OK'),
          );
        },
      ),
    );
    return dio;
  }

  test('a plugin fetch claims its host only while it is in flight', () async {
    final claimed = <String, bool>{};
    await guardedFetch<String>(
      recordingDio(claimed),
      'https://site.example.com/page',
    );
    expect(claimed['site.example.com'], isTrue);
    expect(ConnectionVetting.isRequired('site.example.com'), isFalse);
  });

  test('every redirect hop claims its own host', () async {
    final claimed = <String, bool>{};
    final dio = recordingDio(
      claimed,
      routes: {
        'https://a.example.com/start': (o) =>
            _redirect(o, 'https://b.example.com/end'),
      },
    );
    await guardedFetch<String>(dio, 'https://a.example.com/start');
    expect(claimed, {'a.example.com': true, 'b.example.com': true});
    expect(ConnectionVetting.isRequired('a.example.com'), isFalse);
    expect(ConnectionVetting.isRequired('b.example.com'), isFalse);
  });

  test(
    'a host the user named is not claimed — it may be on their LAN',
    () async {
      final claimed = <String, bool>{};
      await guardedFetch<String>(
        recordingDio(claimed),
        'http://repo.example.com/plugin.js',
        trustedHosts: {'repo.example.com'},
      );
      expect(claimed['repo.example.com'], isFalse);
    },
  );

  test('the claim is released when the request fails', () async {
    await expectLater(
      guardedFetch<String>(
        recordingDio(<String, bool>{}, fail: true),
        'https://down.example.com/',
      ),
      throwsA(isA<DioException>()),
    );
    expect(ConnectionVetting.isRequired('down.example.com'), isFalse);
  });
}
