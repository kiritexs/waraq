// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// DNS rebinding: the connection must go to the address the guard checked.
//
// The attack: a plugin requests a name whose DNS the attacker runs. The
// guard's lookup gets a public address and lets it through; a moment later
// the connection's own lookup gets 127.0.0.1 or 192.168.1.1, and the plugin
// reads the internal response. `vetted_connection.dart` closes it by
// connecting from ONE lookup that is checked.
//
// Real sockets on 127.0.0.1, no real DNS: lookups are faked, and a local
// server stands in for the "internal service" the attack is after.

import 'dart:io';

import 'package:dio/dio.dart';
import 'package:dio/io.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:novel/core/network/guarded_fetch.dart';
import 'package:novel/core/network/url_guard.dart';
import 'package:novel/core/network/vetted_connection.dart';

/// A local server that counts the connections it receives.
class _Target {
  _Target._(this.server);

  static Future<_Target> start() async {
    final target = _Target._(
      await ServerSocket.bind(InternetAddress.loopbackIPv4, 0),
    );
    target.server.listen((socket) {
      target.connections++;
      socket.destroy();
    });
    return target;
  }

  final ServerSocket server;
  int connections = 0;
  int get port => server.port;
  Future<void> close() => server.close();
}

void main() {
  late _Target target;
  setUp(() async => target = await _Target.start());
  tearDown(() => target.close());

  group('ConnectionVetting', () {
    test('claims are counted per host and released once each', () {
      final first = ConnectionVetting.require('Host.Example.com');
      final second = ConnectionVetting.require('host.example.com');
      expect(ConnectionVetting.isRequired('host.example.com'), isTrue);

      first();
      first(); // a second call must not release the other claim
      expect(ConnectionVetting.isRequired('host.example.com'), isTrue);

      second();
      expect(ConnectionVetting.isRequired('host.example.com'), isFalse);
    });
  });

  group('vettedConnectionFactory', () {
    test('a host being fetched for a plugin is refused when its answer '
        'turns private — before any connection is made', () async {
      final release = ConnectionVetting.require('rebind.attacker.com');
      addTearDown(release);
      final connect = vettedConnectionFactory(
        lookup: (_) async => [InternetAddress('127.0.0.1')],
      );

      await expectLater(
        connect(
          Uri.parse('http://rebind.attacker.com:${target.port}/'),
          null,
          null,
        ),
        throwsA(
          isA<SocketException>().having(
            (e) => e.message,
            'message',
            contains('Blocked host'),
          ),
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(target.connections, 0, reason: 'it reached the internal service');
    });

    test('a vetted host connects to EXACTLY the address it checked, '
        'from one lookup', () async {
      final release = ConnectionVetting.require('pinned.example.com');
      addTearDown(release);
      var lookups = 0;
      final connect = vettedConnectionFactory(
        lookup: (_) async {
          lookups++;
          return [InternetAddress('127.0.0.1')];
        },
        // Loopback stands in for a public address here, so the pinned path
        // can be followed to a real socket.
        isBlocked: (_) => false,
      );

      final task = await connect(
        Uri.parse('http://pinned.example.com:${target.port}/'),
        null,
        null,
      );
      final socket = await task.socket;
      addTearDown(socket.destroy);

      expect(socket.remoteAddress.address, '127.0.0.1');
      expect(socket.remotePort, target.port);
      expect(lookups, 1, reason: 'a second lookup is what rebinding exploits');
    });

    test('a host nobody is vetting connects as dart:io would', () async {
      var lookups = 0;
      final connect = vettedConnectionFactory(
        lookup: (_) async {
          lookups++;
          return const [];
        },
      );

      final task = await connect(
        Uri.parse('http://127.0.0.1:${target.port}/'),
        null,
        null,
      );
      final socket = await task.socket;
      addTearDown(socket.destroy);

      expect(socket.remotePort, target.port);
      expect(lookups, 0);
    });

    test(
      'through a proxy it connects to the proxy, as dart:io would',
      () async {
        final release = ConnectionVetting.require('far.example.com');
        addTearDown(release);
        final connect = vettedConnectionFactory(
          lookup: (_) async => fail('the proxy resolves the target, not us'),
        );

        final task = await connect(
          Uri.parse('http://far.example.com/'),
          '127.0.0.1',
          target.port,
        );
        final socket = await task.socket;
        addTearDown(socket.destroy);
        expect(socket.remotePort, target.port);
      },
    );
  });

  group('connectToFirst', () {
    test('falls through an address that refuses to one that answers', () async {
      // Nothing listens on IPv6 loopback at this port, so ::1 is refused
      // (or unavailable) and 127.0.0.1 must win.
      final task = await connectToFirst([
        InternetAddress.loopbackIPv6,
        InternetAddress.loopbackIPv4,
      ], target.port);
      final socket = await task.socket;
      addTearDown(socket.destroy);
      expect(socket.remoteAddress.address, '127.0.0.1');
    });

    test('fails when every address refuses', () async {
      final closed = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      final port = closed.port;
      await closed.close();

      final task = await connectToFirst([InternetAddress.loopbackIPv4], port);
      await expectLater(task.socket, throwsA(isA<SocketException>()));
    });
  });

  // The whole attack, through the shared stack: Dio → guardedFetch → the
  // factory. The guard's own lookup answers public; every lookup after it
  // answers loopback, where the "internal service" listens.
  group('end to end', () {
    late Future<List<InternetAddress>> Function(String) realLookup;
    setUp(() => realLookup = hostLookup);
    tearDown(() => hostLookup = realLookup);

    test('a rebinding answer never reaches the internal service', () async {
      var calls = 0;
      hostLookup = (host) async => [
        InternetAddress(calls++ == 0 ? '93.184.216.34' : '127.0.0.1'),
      ];
      final dio = Dio()
        ..httpClientAdapter = IOHttpClientAdapter(
          createHttpClient: () =>
              HttpClient()..connectionFactory = vettedConnectionFactory(),
        );
      addTearDown(dio.close);

      await expectLater(
        guardedFetch<String>(
          dio,
          'http://rebind.attacker.com:${target.port}/secret',
        ),
        throwsA(
          isA<DioException>().having(
            (e) => e.error.toString(),
            'error',
            contains('Blocked host'),
          ),
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(target.connections, 0, reason: 'the plugin read localhost');
      expect(calls, greaterThanOrEqualTo(2));
    });
  });
}
