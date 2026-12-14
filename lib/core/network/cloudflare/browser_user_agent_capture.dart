// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Learns the User-Agent of the user's OWN browser, for the manual
// Cloudflare solve.
//
// A `cf_clearance` only works together with the User-Agent of the browser
// that earned it, and the app cannot know which browser that is — the
// field used to start empty and the user had to look the string up
// ("what is my user agent") and paste it. Now "Open in browser" opens a
// one-time address on this computer instead of the site: the browser asks
// it for the page, and that request carries the browser's own User-Agent
// header. We keep the header and answer with a redirect to the site, so
// the user lands where they meant to go and the field fills itself.
//
// Safety: the server listens on 127.0.0.1 only (nothing off this
// machine can reach it), answers ONE unguessable path, redirects only to
// the URL the app was already opening, and closes [kUserAgentCaptureLinger]
// after the first visit, or after [kUserAgentCaptureTimeout] with none.
// Nothing is sent anywhere.
//
// It lingers rather than closing at the first answer because a browser
// may ask twice (Chrome can pre-load a link before opening it): a
// one-answer server left the real visit on "this site can't be reached"
// at 127.0.0.1. Later visits are forwarded too; the first User-Agent is
// the one kept.

import 'dart:async';
import 'dart:io';
import 'dart:math';

import '../../utils/logger.dart';

/// How long the one-time address waits for the browser.
const Duration kUserAgentCaptureTimeout = Duration(minutes: 5);

/// How long it keeps forwarding after the first visit.
const Duration kUserAgentCaptureLinger = Duration(minutes: 1);

class BrowserUserAgentCapture {
  BrowserUserAgentCapture._(
    this._server,
    this._token,
    this._target,
    this._linger,
  ) : _port = _server.port;

  final Duration _linger;

  final HttpServer _server;

  /// Read once: a closed server no longer has one.
  final int _port;
  final String _token;
  final Uri _target;
  final Completer<String?> _userAgent = Completer<String?>();
  Timer? _deadline;
  bool _closed = false;

  /// Starts listening; open [address] in the user's browser.
  static Future<BrowserUserAgentCapture> start(
    Uri target, {
    Duration timeout = kUserAgentCaptureTimeout,
    Duration linger = kUserAgentCaptureLinger,
  }) async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final random = Random.secure();
    final token = List.generate(
      16,
      (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
    final capture = BrowserUserAgentCapture._(server, token, target, linger);
    capture._deadline = Timer(timeout, capture.close);
    server.listen(capture._handle, onError: (_) => capture.close());
    return capture;
  }

  /// The one-time address to open in the browser.
  Uri get address => Uri(
    scheme: 'http',
    host: InternetAddress.loopbackIPv4.address,
    port: _port,
    path: '/$_token',
  );

  /// The browser's User-Agent once it has visited [address]; null if it
  /// never did (closed, timed out, or the header was missing).
  Future<String?> get userAgent => _userAgent.future;

  Future<void> _handle(HttpRequest request) async {
    final response = request.response;
    final ours = request.method == 'GET' && request.uri.path == '/$_token';
    if (ours && !_userAgent.isCompleted) {
      // Record it before answering: browsers often drop a connection
      // early (pre-connects), and a failed reply must not lose the UA.
      final ua = request.headers.value(HttpHeaders.userAgentHeader)?.trim();
      _userAgent.complete(ua == null || ua.isEmpty ? null : ua);
      // Keep forwarding a little longer, then go.
      _deadline?.cancel();
      _deadline = Timer(_linger, close);
    }
    try {
      if (ours) {
        response
          ..statusCode = HttpStatus.found
          ..headers.set(HttpHeaders.locationHeader, _target.toString())
          ..headers.set(HttpHeaders.cacheControlHeader, 'no-store');
      } else {
        response.statusCode = HttpStatus.notFound;
      }
      await response.close();
    } catch (e) {
      // The browser hung up; nothing to answer.
      log.d('[cf] user-agent capture: reply not sent ($e)');
    }
  }

  /// Stops listening. Safe to call more than once.
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    _deadline?.cancel();
    if (!_userAgent.isCompleted) _userAgent.complete(null);
    await _server.close(force: true);
  }
}
