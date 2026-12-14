// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Makes a plugin's connection go to the address the SSRF guard checked.
//
// THE HOLE THIS CLOSES
// --------------------
// `guardedFetch` looks a host up and refuses it when any answer is
// loopback, private or link-local. dart:io's HttpClient then connected —
// and looked the host up AGAIN. A name whose DNS an attacker runs can
// answer the check with a public address and the connection, a moment
// later, with 127.0.0.1 or 192.168.1.1 ("DNS rebinding"), and the plugin
// reads the internal response.
//
// So the lookup that counts is the one the socket is opened from. This is
// the shared HttpClient's `connectionFactory`: for a host a guarded fetch
// is using right now (`ConnectionVetting`), it resolves once, refuses a
// blocked answer, and connects to exactly the addresses it checked. Every
// other host connects as dart:io would — a repository the user typed is
// deliberately unguarded and must keep working on a LAN.
//
// What this rests on, read from dart:io's `http_impl.dart` (Dart 3.14):
//  - With a factory set, HttpClient does NO TLS for a direct https request:
//    the factory returns the secure socket. Here that is
//    `SecureSocket.secure` over the vetted socket with the REAL host name,
//    so SNI and the certificate check are against the name, never the IP.
//  - `HttpClient.connectionTimeout` still wraps the socket the factory
//    returns.
//  - Through a proxy the factory is handed the proxy, and the PROXY
//    resolves the target, so nothing can be pinned; the guard's own lookup
//    is all that applies there. HttpClient takes its proxy from the
//    http_proxy / https_proxy environment variables by default.
//  - The client's `badCertificateCallback`, `SecurityContext` and key log
//    are not applied on this path; the app sets none of them.

import 'dart:async';
import 'dart:io';

import 'url_guard.dart';

/// Hosts a guarded fetch is using, whose connections must therefore go to
/// a vetted address.
///
/// Counted per host: concurrent fetches to one host each hold a claim, and
/// vetting stops when the last is released. Process-wide because the
/// factory is a plain function that sees nothing but the URL; it and
/// `guardedFetch` both run on the main isolate, where Dio lives.
abstract final class ConnectionVetting {
  static final Map<String, int> _claims = {};

  /// Requires vetting for [host] until the returned function is called.
  /// Calling it again does nothing.
  static void Function() require(String host) {
    final key = host.toLowerCase();
    _claims.update(key, (n) => n + 1, ifAbsent: () => 1);
    var released = false;
    return () {
      if (released) return;
      released = true;
      final left = (_claims[key] ?? 1) - 1;
      if (left <= 0) {
        _claims.remove(key);
      } else {
        _claims[key] = left;
      }
    };
  }

  static bool isRequired(String host) =>
      _claims.containsKey(host.toLowerCase());
}

/// The shape of `HttpClient.connectionFactory`.
typedef SocketFactory =
    Future<ConnectionTask<Socket>> Function(
      Uri url,
      String? proxyHost,
      int? proxyPort,
    );

/// The shared HttpClient's connection factory.
///
/// [lookup] and [isBlocked] default to the guard's own (`hostLookup`, read
/// at call time, and `isBlockedAddress`); tests replace them.
SocketFactory vettedConnectionFactory({
  Future<List<InternetAddress>> Function(String host)? lookup,
  bool Function(InternetAddress address)? isBlocked,
}) {
  return (Uri url, String? proxyHost, int? proxyPort) async {
    if (proxyHost != null && proxyPort != null) {
      return Socket.startConnect(proxyHost, proxyPort);
    }
    final host = url.host;
    final port = url.port; // 80 / 443 when the URL names none
    final secure = url.isScheme('https');

    if (!ConnectionVetting.isRequired(host)) {
      return secure
          ? SecureSocket.startConnect(host, port)
          : Socket.startConnect(host, port);
    }

    final addresses = await (lookup ?? hostLookup)(host);
    if (addresses.isEmpty) {
      throw SocketException('No address found for "$host"');
    }
    for (final address in addresses) {
      if ((isBlocked ?? isBlockedAddress)(address)) {
        throw SocketException(
          'Blocked host "$host": it now resolves to ${address.address} '
          '(loopback / private / link-local)',
        );
      }
    }

    final task = await connectToFirst(addresses, port);
    if (!secure) return task;
    return ConnectionTask.fromSocket(
      task.socket.then((socket) async {
        try {
          return await SecureSocket.secure(socket, host: host);
        } catch (_) {
          socket.destroy();
          rethrow;
        }
      }),
      task.cancel,
    );
  };
}

/// Connects to the first of [addresses] that accepts, in order, starting
/// the next attempt when one fails or after [stagger] — how dart:io
/// connects to a host NAME, done here over a list that has been vetted. The
/// stagger is what keeps an unreachable IPv6 address from holding up a
/// working IPv4 one for the whole connect timeout.
Future<ConnectionTask<Socket>> connectToFirst(
  List<InternetAddress> addresses,
  int port, {
  Duration stagger = const Duration(milliseconds: 250),
}) async {
  final winner = Completer<Socket>();
  final pending = <ConnectionTask<Socket>>[];
  var next = 0;
  var failed = 0;
  Timer? timer;

  void giveUp(Object error, StackTrace stack) {
    if (!winner.isCompleted) winner.completeError(error, stack);
  }

  void onFailure(Object error, StackTrace stack, void Function() tryNext) {
    failed++;
    if (failed == addresses.length) {
      giveUp(error, stack);
    } else {
      tryNext();
    }
  }

  late void Function() tryNext;
  tryNext = () {
    timer?.cancel();
    if (winner.isCompleted || next >= addresses.length) return;
    final address = addresses[next++];
    Socket.startConnect(address, port).then((task) {
      if (winner.isCompleted) {
        task.cancel();
        return;
      }
      pending.add(task);
      task.socket.then(
        (socket) {
          pending.remove(task);
          if (winner.isCompleted) {
            socket.destroy();
            return;
          }
          timer?.cancel();
          winner.complete(socket);
          for (final other in pending) {
            other.cancel();
          }
          pending.clear();
        },
        onError: (Object e, StackTrace st) {
          pending.remove(task);
          onFailure(e, st, tryNext);
        },
      );
    }, onError: (Object e, StackTrace st) => onFailure(e, st, tryNext));
    if (next < addresses.length) timer = Timer(stagger, tryNext);
  };

  tryNext();
  return ConnectionTask.fromSocket(winner.future, () {
    timer?.cancel();
    for (final task in pending) {
      task.cancel();
    }
    pending.clear();
    giveUp(
      const SocketException('Connection attempt cancelled'),
      StackTrace.current,
    );
  });
}
