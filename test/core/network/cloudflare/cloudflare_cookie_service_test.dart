// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// CloudflareCookieService — applies a manual/extracted clearance (cookie
// → jar, UA → pinned store) and verifies it via a re-fetch.

import 'dart:io';
import 'dart:typed_data';

import 'package:cookie_jar/cookie_jar.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:novel/core/network/cloudflare/cloudflare_cookie_service.dart';
import 'package:novel/core/network/cloudflare/cloudflare_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Adapter implements HttpClientAdapter {
  _Adapter({this.status = 200, this.body = '<html>ok</html>', this.throwIt});

  int status;
  String body;
  DioException Function(RequestOptions)? throwIt;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    if (throwIt != null) throw throwIt!(options);
    return ResponseBody.fromString(body, status);
  }
}

CloudflareCookieService _service(_Adapter adapter, CookieJar jar) {
  final dio = Dio();
  dio.httpClientAdapter = adapter;
  return CloudflareCookieService(dio: dio, cookieJar: jar);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    CloudflareStore.instance.resetForTest();
  });
  tearDown(() => CloudflareStore.instance.resetForTest());

  test('applyClearance writes the cookie + pins the UA', () async {
    final jar = CookieJar();
    final svc = _service(_Adapter(), jar);
    final url = Uri.parse('https://protected.test/series/x');

    await svc.applyClearance(
      url: url,
      cfClearance: 'CF_VALUE_123',
      userAgent: 'SolverUA/1.0',
    );

    final cookies = await jar.loadForRequest(url);
    final cf = cookies.where((c) => c.name == 'cf_clearance');
    expect(cf, isNotEmpty);
    expect(cf.first.value, 'CF_VALUE_123');
    expect(
      CloudflareStore.instance.userAgentFor('protected.test'),
      'SolverUA/1.0',
    );
  });

  test('cf_clearance is host-only — does NOT leak to subdomains', () async {
    final jar = CookieJar();
    final svc = _service(_Adapter(), jar);
    final url = Uri.parse('https://protected.test/series/x');
    await svc.applyClearance(url: url, cfClearance: 'V', userAgent: 'UA');

    // Exact host (any path): present.
    final onHost = await jar.loadForRequest(
      Uri.parse('https://protected.test/anything'),
    );
    expect(onHost.any((c) => c.name == 'cf_clearance'), isTrue);

    // Subdomain: absent — a domain-scoped cookie would have leaked here.
    final onSub = await jar.loadForRequest(
      Uri.parse('https://api.protected.test/anything'),
    );
    expect(onSub.any((c) => c.name == 'cf_clearance'), isFalse);
  });

  test('testConnection → success when real content comes back', () async {
    final svc = _service(
      _Adapter(status: 200, body: '<html>Chapter</html>'),
      CookieJar(),
    );
    final r = await svc.testConnection(Uri.parse('https://protected.test/'));
    expect(r, CloudflareTestResult.success);
  });

  test(
    'testConnection → stillChallenged when a challenge comes back',
    () async {
      final svc = _service(
        _Adapter(status: 403, body: '<title>Just a moment...</title>'),
        CookieJar(),
      );
      final r = await svc.testConnection(Uri.parse('https://protected.test/'));
      expect(r, CloudflareTestResult.stillChallenged);
    },
  );

  test('testConnection → networkError when the fetch throws', () async {
    final svc = _service(
      _Adapter(
        throwIt: (o) => DioException(
          requestOptions: o,
          type: DioExceptionType.connectionError,
          error: const SocketException('down'),
        ),
      ),
      CookieJar(),
    );
    final r = await svc.testConnection(Uri.parse('https://protected.test/'));
    expect(r, CloudflareTestResult.networkError);
  });

  test('clear forgets the pinned UA', () async {
    final jar = CookieJar();
    final svc = _service(_Adapter(), jar);
    final url = Uri.parse('https://protected.test/');
    await svc.applyClearance(url: url, cfClearance: 'V', userAgent: 'UA');
    expect(CloudflareStore.instance.isSolved('protected.test'), isTrue);
    await svc.clear(url);
    expect(CloudflareStore.instance.isSolved('protected.test'), isFalse);
  });

  group('importCookies (the sign-in screen\'s Done)', () {
    final url = Uri.parse('https://chikari.moe/');

    test(
      'replaces the host\'s old cookies instead of adding to them',
      () async {
        final jar = CookieJar();
        await jar.saveFromResponse(url, [Cookie('session', 'old')]);
        await _service(
          _Adapter(),
          jar,
        ).importCookies(url: url, cookies: [(name: 'session', value: 'new')]);
        final sent = await jar.loadForRequest(url);
        expect(sent.where((c) => c.name == 'session').map((c) => c.value), [
          'new',
        ]);
      },
    );

    test(
      'keeps a hand-pasted Cloudflare pass the browser does not have',
      () async {
        final jar = CookieJar();
        await jar.saveFromResponse(url, [
          Cookie('cf_clearance', 'pasted'),
          Cookie('session', 'old'),
        ]);
        await _service(
          _Adapter(),
          jar,
        ).importCookies(url: url, cookies: [(name: 'session', value: 'new')]);
        final sent = await jar.loadForRequest(url);
        String? valueOf(String name) =>
            sent.where((c) => c.name == name).map((c) => c.value).firstOrNull;
        expect(valueOf('cf_clearance'), 'pasted');
        expect(valueOf('session'), 'new');
      },
    );

    test('a pass from the browser replaces the pasted one', () async {
      final jar = CookieJar();
      await jar.saveFromResponse(url, [Cookie('cf_clearance', 'pasted')]);
      await _service(_Adapter(), jar).importCookies(
        url: url,
        cookies: [(name: 'cf_clearance', value: 'fresh')],
      );
      final sent = await jar.loadForRequest(url);
      expect(sent.where((c) => c.name == 'cf_clearance').map((c) => c.value), [
        'fresh',
      ]);
    });

    test('skips a cookie Dart refuses and keeps the rest', () async {
      final jar = CookieJar();
      final count = await _service(_Adapter(), jar).importCookies(
        url: url,
        cookies: [
          (name: 'theme', value: 'dark mode, "quoted"'), // refused by dart:io
          (name: 'cid', value: 'abc'),
        ],
      );
      expect(count, 1);
      expect((await jar.loadForRequest(url)).map((c) => c.name), ['cid']);
    });

    test('a plain login does not pin the browser\'s User-Agent', () async {
      await _service(_Adapter(), CookieJar()).importCookies(
        url: url,
        cookies: [(name: 'session', value: 'abc')],
        userAgent: 'Mozilla/5.0 WebView',
      );
      expect(CloudflareStore.instance.userAgentFor(url.host), isNull);
    });

    test('a Cloudflare clearance pins it', () async {
      await _service(_Adapter(), CookieJar()).importCookies(
        url: url,
        cookies: [(name: 'cf_clearance', value: 'abc')],
        userAgent: 'Mozilla/5.0 WebView',
      );
      expect(
        CloudflareStore.instance.userAgentFor(url.host),
        'Mozilla/5.0 WebView',
      );
    });

    test('an empty User-Agent never marks a host solved', () async {
      await CloudflareStore.instance.save(url.host, '  ');
      expect(CloudflareStore.instance.isSolved(url.host), isFalse);
    });
  });
}
