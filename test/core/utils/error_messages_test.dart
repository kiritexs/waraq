// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Error → user-message mapping. Pins the connection-error needle
// detection, the Cloudflare URL extraction (including the wrapped
// PluginException string form), and the localized message resolution.

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:novel/core/network/cloudflare/cloudflare_exception.dart';
import 'package:novel/core/utils/error_messages.dart';
import 'package:novel/l10n/app_localizations_delegates.dart';
import 'package:novel/l10n/generated/app_localizations.dart';

void main() {
  group('isConnectionError', () {
    test('true for the common network failure signatures', () {
      for (final s in const [
        'SocketException: Failed host lookup',
        'DioException [connectionError]',
        'Connection reset by peer',
        'Connection closed before full header was received',
        'connection timed out',
        'Network is unreachable',
        'socket is not connected',
        'TimeoutException after 0:00:30',
      ]) {
        expect(isConnectionError(s), isTrue, reason: s);
      }
    });

    test('false for a plugin parse / shape error', () {
      expect(
        isConnectionError(
          'PluginException(x): "getChapter" expected an object',
        ),
        isFalse,
      );
      expect(isConnectionError('no chapters found'), isFalse);
      expect(isConnectionError(null), isFalse);
    });

    test('matching is case-insensitive', () {
      expect(isConnectionError('SOCKETEXCEPTION'), isTrue);
    });
  });

  group('cloudflareUrlFromError', () {
    test('extracts the URL from a raw CloudflareException', () {
      final e = CloudflareException(Uri.parse('https://protected.test/x'));
      expect(cloudflareUrlFromError(e)?.host, 'protected.test');
    });

    test('extracts the URL from the wrapped PluginException string form', () {
      // What actually reaches the UI after the worker→main wrapping.
      final wrapped =
          'PluginException(kol): ${CloudflareException.marker} '
          'https://free.kolnovel.com/series/x/';
      final url = cloudflareUrlFromError(wrapped);
      expect(url, isNotNull);
      expect(url!.host, 'free.kolnovel.com');
    });

    test('null for a non-Cloudflare error', () {
      expect(cloudflareUrlFromError('SocketException'), isNull);
      expect(cloudflareUrlFromError(null), isNull);
    });
  });

  group('isCloudflareError', () {
    test('true only when a CF URL can be recovered', () {
      expect(
        isCloudflareError(CloudflareException(Uri.parse('https://x.test'))),
        isTrue,
      );
      expect(isCloudflareError('Failed host lookup'), isFalse);
    });
  });

  group('isPluginError', () {
    test('true for a plugin that threw / returned a bad shape', () {
      expect(
        isPluginError('PluginException(kol): "getChapter" expected an object'),
        isTrue,
      );
    });

    test('false when the PluginException wraps a CONNECTION error', () {
      expect(
        isPluginError('PluginException(kol): SocketException: host lookup'),
        isFalse,
      );
    });

    test('false when the PluginException wraps a CLOUDFLARE challenge', () {
      expect(
        isPluginError(
          'PluginException(kol): ${CloudflareException.marker} https://x.test/',
        ),
        isFalse,
      );
    });

    test('false for a non-plugin error + null', () {
      expect(isPluginError('some random failure'), isFalse);
      expect(isPluginError(null), isFalse);
    });
  });

  group('pluginIdFromError', () {
    test('extracts the id from a PluginException string', () {
      expect(pluginIdFromError('PluginException(free.kol): boom'), 'free.kol');
    });

    test('null for the "?" sentinel id + a non-plugin error', () {
      expect(pluginIdFromError('PluginException(?): boom'), isNull);
      expect(pluginIdFromError('SocketException'), isNull);
      expect(pluginIdFromError(null), isNull);
    });
  });

  group('isDisableablePluginError', () {
    test('true only when a plugin error has a recoverable id', () {
      expect(
        isDisableablePluginError('PluginException(kol): bad shape'),
        isTrue,
      );
    });

    test('false for a plugin error whose id is the "?" sentinel', () {
      // This is the gap the helper closes: such an error must still get a
      // snackbar (the banner bails), so screens gate the snackbar on this.
      expect(isDisableablePluginError('PluginException(?): boom'), isFalse);
    });

    test('false for connection / non-plugin errors', () {
      expect(isDisableablePluginError('SocketException'), isFalse);
      expect(isDisableablePluginError(null), isFalse);
    });
  });

  group('connectionErrorMessage (localized)', () {
    testWidgets('returns the localized line for a network error, else null', (
      tester,
    ) async {
      late BuildContext ctx;
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: kAppLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (c) {
              ctx = c;
              return const SizedBox();
            },
          ),
        ),
      );
      final t = AppLocalizations.of(ctx);
      // Offline: the name could not even be resolved.
      expect(
        connectionErrorMessage(
          ctx,
          'SocketException: Failed host lookup: kolnovel.com',
        ),
        t.errorNoConnection,
      );
      // Online, but the source dropped or refused it: not "no internet".
      for (final e in [
        'Exception: Connection reset by peer',
        'SocketException: Connection refused',
        'TimeoutException after 0:00:30',
        'SocketException',
      ]) {
        expect(
          connectionErrorMessage(ctx, e),
          t.errorSourceUnreachable,
          reason: e,
        );
      }
      expect(connectionErrorMessage(ctx, 'parse error'), isNull);
    });
  });
}
