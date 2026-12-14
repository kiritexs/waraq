// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Pins the interceptor's two behaviours:
//   - a challenge response is converted into a CloudflareException
//   - a solved host's pinned UA is applied on outgoing requests
//
// Uses a fake HttpClientAdapter so the synthetic response flows through
// the FULL interceptor chain (including CloudflareInterceptor.onResponse)
// exactly as a real transport response would — resolving from a terminal
// onRequest interceptor would skip the earlier onResponse handlers.

import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:novel/core/network/cloudflare/cloudflare_exception.dart';
import 'package:novel/core/network/cloudflare/cloudflare_interceptor.dart';
import 'package:novel/core/network/cloudflare/cloudflare_store.dart';

class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter({
    required this.status,
    required this.body,
    this.headers = const {},
  });

  final int status;
  final String body;
  final Map<String, List<String>> headers;

  /// Captures the outgoing User-Agent so UA-pinning can be asserted.
  String? sentUserAgent;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    sentUserAgent = options.headers['User-Agent'] as String?;
    return ResponseBody.fromString(body, status, headers: headers);
  }
}

Dio _dioWith(_FakeAdapter adapter) {
  final dio = Dio();
  dio.interceptors.add(CloudflareInterceptor());
  dio.httpClientAdapter = adapter;
  return dio;
}

void main() {
  setUp(() => CloudflareStore.instance.resetForTest());
  tearDown(() => CloudflareStore.instance.resetForTest());

  test(
    'challenge response → DioException carrying a CloudflareException',
    () async {
      final dio = _dioWith(
        _FakeAdapter(
          status: 403,
          body: '<title>Just a moment...</title>',
          headers: {
            'server': ['cloudflare'],
          },
        ),
      );
      await expectLater(
        dio.get<String>(
          'https://protected.test/series/x',
          options: Options(validateStatus: (s) => s != null && s < 600),
        ),
        throwsA(
          isA<DioException>().having(
            (e) => e.error,
            'error',
            isA<CloudflareException>().having(
              (c) => c.url.host,
              'url.host',
              'protected.test',
            ),
          ),
        ),
      );
    },
  );

  test('normal content passes through untouched', () async {
    final dio = _dioWith(
      _FakeAdapter(
        status: 200,
        body: '<html>Chapter 1</html>',
        headers: {
          'server': ['cloudflare'],
        },
      ),
    );
    final resp = await dio.get<String>('https://protected.test/series/x');
    expect(resp.statusCode, 200);
    expect(resp.data, contains('Chapter 1'));
  });

  test('pinned UA is applied to a solved host on request', () async {
    await CloudflareStore.instance.save('protected.test', 'SolvedUA/9.9');
    final adapter = _FakeAdapter(status: 200, body: 'ok');
    final dio = _dioWith(adapter);
    await dio.get<String>(
      'https://protected.test/page',
      options: Options(headers: {'User-Agent': 'Default/1.0'}),
    );
    expect(adapter.sentUserAgent, 'SolvedUA/9.9');
  });

  test('un-solved host keeps its original UA', () async {
    final adapter = _FakeAdapter(status: 200, body: 'ok');
    final dio = _dioWith(adapter);
    await dio.get<String>(
      'https://open.test/page',
      options: Options(headers: {'User-Agent': 'Default/1.0'}),
    );
    expect(adapter.sentUserAgent, 'Default/1.0');
  });
}
