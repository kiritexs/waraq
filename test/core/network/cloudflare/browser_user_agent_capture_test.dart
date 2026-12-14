// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// The manual Cloudflare solve learns the user's browser's User-Agent from
// the browser's own request to a one-time local address, then sends the
// browser on to the site.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:novel/core/network/cloudflare/browser_user_agent_capture.dart';

void main() {
  final target = Uri.parse('https://example.test/novel/1');
  const ua =
      'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 '
      '(KHTML, like Gecko) Chrome/143.0.0.0 Safari/537.36';

  Future<HttpClientResponse> visit(Uri address, {String? userAgent}) async {
    final client = HttpClient()..userAgent = userAgent;
    try {
      final request = await client.getUrl(address)
        ..followRedirects = false;
      final response = await request.close();
      await response.drain<void>();
      return response;
    } finally {
      client.close();
    }
  }

  test("keeps the browser's User-Agent and sends it on to the site", () async {
    final capture = await BrowserUserAgentCapture.start(target);
    expect(capture.address.host, '127.0.0.1');
    final response = await visit(capture.address, userAgent: ua);
    expect(response.statusCode, HttpStatus.found);
    expect(response.headers.value(HttpHeaders.locationHeader), '$target');
    expect(await capture.userAgent, ua);
    await capture.close();
  });

  // A browser may ask twice (Chrome can pre-load a link): every visit is
  // forwarded for a while, and the FIRST User-Agent is the one kept.
  test('forwards a second visit too, keeping the first User-Agent', () async {
    final capture = await BrowserUserAgentCapture.start(target);
    await visit(capture.address, userAgent: ua);
    final again = await visit(capture.address, userAgent: 'Other/1.0');
    expect(again.statusCode, HttpStatus.found);
    expect(await capture.userAgent, ua);
    await capture.close();
  });

  test('closes a while after the first visit', () async {
    final capture = await BrowserUserAgentCapture.start(
      target,
      linger: const Duration(milliseconds: 50),
    );
    await visit(capture.address, userAgent: ua);
    await Future<void>.delayed(const Duration(milliseconds: 200));
    await expectLater(
      visit(capture.address, userAgent: ua),
      throwsA(isA<SocketException>()),
    );
  });

  test('any other path is not found and captures nothing', () async {
    final capture = await BrowserUserAgentCapture.start(target);
    final wrong = capture.address.replace(path: '/guess');
    final response = await visit(wrong, userAgent: ua);
    expect(response.statusCode, HttpStatus.notFound);
    await capture.close();
    expect(await capture.userAgent, isNull);
  });

  test('gives up after its deadline', () async {
    final capture = await BrowserUserAgentCapture.start(
      target,
      timeout: const Duration(milliseconds: 50),
    );
    expect(await capture.userAgent, isNull);
  });

  // Chrome often opens a connection and drops it before reading the reply
  // (pre-connects, a tab closed at once). The User-Agent must still be
  // kept, and the dropped reply must not become an uncaught error.
  test('keeps the User-Agent when the browser hangs up early', () async {
    final capture = await BrowserUserAgentCapture.start(target);
    final socket = await Socket.connect(
      capture.address.host,
      capture.address.port,
    );
    socket.write(
      'GET ${capture.address.path} HTTP/1.1\r\n'
      'Host: ${capture.address.host}:${capture.address.port}\r\n'
      'User-Agent: $ua\r\n\r\n',
    );
    await socket.flush();
    socket.destroy();
    expect(await capture.userAgent.timeout(const Duration(seconds: 5)), ua);
    await capture.close();
  });
}
