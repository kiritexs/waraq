// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// app_dio interceptor chain — the retry policy in particular (the
// idempotent + transient-only scope added in the hardening pass).
// Exercised through buildAppDio() against a fake HttpClientAdapter so
// the real interceptor stack runs without sockets.

import 'dart:io';
import 'dart:typed_data';

import 'package:cookie_jar/cookie_jar.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:novel/core/network/app_dio.dart';
import 'package:novel/core/network/retry_status.dart';

/// Adapter that fails the first [failCount] calls with [error], then
/// returns 200. Counts total calls so "did we retry?" is observable.
class _ScriptedAdapter implements HttpClientAdapter {
  _ScriptedAdapter({this.failCount = 0, this.error, this.status = 200});

  int failCount;
  final DioException Function(RequestOptions)? error;
  final int status;
  int calls = 0;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    calls++;
    if (calls <= failCount && error != null) {
      throw error!(options);
    }
    return ResponseBody.fromString('<html>ok</html>', status);
  }
}

Dio _dioWith(_ScriptedAdapter adapter) {
  final dio = buildAppDio(cookieJar: CookieJar());
  dio.httpClientAdapter = adapter;
  return dio;
}

DioException _connError(RequestOptions o) => DioException(
  requestOptions: o,
  type: DioExceptionType.connectionError,
  error: const SocketException('socket is not connected'),
);

void main() {
  setUp(() {
    while (NetworkRetryStatus.instance.isRetrying) {
      NetworkRetryStatus.instance.end();
    }
  });

  test('a transient GET is retried once and then succeeds', () async {
    final adapter = _ScriptedAdapter(failCount: 1, error: _connError);
    final dio = _dioWith(adapter);
    final resp = await dio.get<String>('https://example.test/page');
    expect(resp.statusCode, 200);
    expect(adapter.calls, 2, reason: 'original + one retry');
    // begin/end balanced after the retry window closes.
    expect(NetworkRetryStatus.instance.activeRetries.value, 0);
  });

  test('a POST is NOT retried (non-idempotent)', () async {
    final adapter = _ScriptedAdapter(failCount: 1, error: _connError);
    final dio = _dioWith(adapter);
    await expectLater(
      dio.post<String>('https://example.test/login'),
      throwsA(isA<DioException>()),
    );
    expect(adapter.calls, 1, reason: 'POST must not auto-retry');
  });

  test('a transient failure is retried at most once, then surfaces', () async {
    // Fails twice; one retry isn't enough → the error surfaces.
    final adapter = _ScriptedAdapter(failCount: 2, error: _connError);
    final dio = _dioWith(adapter);
    await expectLater(
      dio.get<String>('https://example.test/page'),
      throwsA(isA<DioException>()),
    );
    expect(adapter.calls, 2, reason: 'original + exactly one retry');
    expect(NetworkRetryStatus.instance.activeRetries.value, 0);
  });

  test('a 404 is NOT retried (not a transient)', () async {
    final adapter = _ScriptedAdapter(status: 404);
    final dio = _dioWith(adapter);
    await expectLater(
      dio.get<String>('https://example.test/missing'),
      throwsA(isA<DioException>()),
    );
    expect(adapter.calls, 1, reason: '4xx is a real answer, not a blip');
  });
}
