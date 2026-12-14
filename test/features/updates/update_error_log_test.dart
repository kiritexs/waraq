// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// The update error log: how a failure is classified (that decides the
// message the user reads) and how the log survives storage.

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:novel/core/utils/error_messages.dart';

import 'package:novel/core/database/database.dart';
import 'package:novel/core/network/cloudflare/cloudflare_exception.dart';
import 'package:novel/core/plugins/plugin_service.dart';
import 'package:novel/core/plugins/plugin_trust_service.dart';
import 'package:novel/core/settings/app_settings_service.dart';
import 'package:novel/features/updates/data/update_error_log.dart';

void main() {
  group('classifyUpdateError', () {
    test('a Cloudflare challenge wrapped by the worker', () {
      // The shape the live probe saw for Royal Road.
      final e = PluginException(
        pluginId: 'royalroad',
        message:
            'Exception: Exception: DioException [bad response]: null Error: '
            '${CloudflareException.marker} https://www.royalroad.com/x',
      );
      expect(classifyUpdateError(e), UpdateErrorKind.cloudflareChallenge);
    });

    test('a Cloudflare block is not offered as a challenge', () {
      final e = PluginException(
        pluginId: 'hizomanga',
        message: 'Error: ${CloudflareBlockedException.marker} https://x.test',
      );
      expect(classifyUpdateError(e), UpdateErrorKind.cloudflareBlocked);
    });

    test('missing, disabled and untrusted sources', () {
      expect(
        classifyUpdateError(
          PluginException(pluginId: 'a', message: 'Plugin not installed'),
        ),
        UpdateErrorKind.sourceMissing,
      );
      expect(
        classifyUpdateError(
          PluginException(pluginId: 'a', message: 'Plugin is disabled'),
        ),
        UpdateErrorKind.sourceDisabled,
      );
      expect(
        classifyUpdateError(const UntrustedPluginException('a')),
        UpdateErrorKind.sourceUntrusted,
      );
    });

    test('the worker timeout is a timeout, not a source error', () {
      final e = PluginException(
        pluginId: 'a',
        message: 'This source took longer than 90s to respond.',
      );
      expect(classifyUpdateError(e), UpdateErrorKind.timeout);
    });

    test('connection failures', () {
      expect(
        classifyUpdateError(
          PluginException(
            pluginId: 'a',
            message: 'SocketException: Failed host lookup',
          ),
        ),
        UpdateErrorKind.connection,
      );
    });

    test("a plugin's own error keeps its readable message", () {
      final e = PluginException(
        pluginId: 'novelfire',
        message:
            'Exception: Exception: NovelFire is not responding (error 522) '
            '— try again later',
      );
      expect(classifyUpdateError(e), UpdateErrorKind.source);
      expect(
        pluginErrorDetail(e),
        'NovelFire is not responding (error 522) — try again later',
      );
    });

    test('the source\'s id tag is dropped; app plumbing is not a message', () {
      expect(
        pluginErrorDetail(
          PluginException(
            pluginId: 'novelsparadise',
            message:
                'Exception: novelsparadise: this link is from before the move',
          ),
        ),
        'this link is from before the move',
      );
      expect(
        pluginErrorDetail(
          PluginException(
            pluginId: 'x',
            message: '"getNovelDetails" expected an object, got Null',
          ),
        ),
        isNull,
      );
      expect(
        pluginErrorDetail(
          PluginException(
            pluginId: 'x',
            message: 'Plugin returned non-JSON: unexpected token',
          ),
        ),
        isNull,
      );
    });

    test("a raw JavaScript error is the plugin's bug, not a message", () {
      final e = PluginException(
        pluginId: 'x',
        message: "Exception: TypeError: cannot read property 'a' of undefined",
      );
      expect(classifyUpdateError(e), UpdateErrorKind.source);
      expect(pluginErrorDetail(e), isNull);
    });

    test('anything else is other', () {
      expect(classifyUpdateError(StateError('boom')), UpdateErrorKind.other);
    });
  });

  group('UpdateErrorLog storage', () {
    late AppDatabase db;
    late AppSettingsService settings;
    setUp(() {
      db = AppDatabase.forTesting(NativeDatabase.memory());
      settings = AppSettingsService(db);
    });
    tearDown(() => db.close());

    test('round-trips through the settings table', () async {
      final log = UpdateErrorLog(
        at: DateTime(2026, 12, 10, 9),
        failures: const [
          UpdateFailure(
            novelId: 3,
            novelTitle: 'رواية',
            sourceId: 'kolnovel',
            kind: UpdateErrorKind.source,
            detail: 'nope',
          ),
          UpdateFailure(
            novelId: 4,
            novelTitle: 'Novel',
            sourceId: 'royalroad',
            kind: UpdateErrorKind.cloudflareChallenge,
          ),
        ],
      );
      await settings.setUpdateErrorLog(log);
      final back = await settings.getUpdateErrorLog();
      expect(back.at, log.at);
      expect(back.failures, log.failures);
    });

    test('never written, corrupt, or half-valid reads safely', () async {
      expect((await settings.getUpdateErrorLog()).isEmpty, isTrue);
      expect(UpdateErrorLog.decode('{oops').isEmpty, isTrue);
      final partial = UpdateErrorLog.decode(
        '{"at":null,"failures":[{"novelId":1},'
        '{"novelId":2,"title":"t","sourceId":"s","kind":"timeout"}]}',
      );
      expect(partial.failures, hasLength(1));
      expect(partial.failures.single.kind, UpdateErrorKind.timeout);
    });

    test('dismissing replaces the seen set, never adds to it', () async {
      UpdateFailure f(int id) => UpdateFailure(
        novelId: id,
        novelTitle: '$id',
        sourceId: 's',
        kind: UpdateErrorKind.connection,
      );
      Future<Set<int>> seen() => settings.watchDismissedUpdateFailures().first;
      expect(await seen(), isEmpty);
      await settings.dismissUpdateFailures([f(1), f(2)]);
      expect(await seen(), {1, 2});
      // 1 recovered; the next dismissal is of 2 alone — so 1 failing
      // again later is news again.
      await settings.dismissUpdateFailures([f(2)]);
      expect(await seen(), {2});
    });

    test('a corrupt seen set reads as nothing seen', () async {
      await settings.set(AppSettingKeys.libraryUpdateErrorsDismissed, '{x');
      expect(await settings.watchDismissedUpdateFailures().first, isEmpty);
      await settings.set(
        AppSettingKeys.libraryUpdateErrorsDismissed,
        '[1,"2",null,3]',
      );
      expect(await settings.watchDismissedUpdateFailures().first, {1, 3});
    });
  });

  test('only a failing novel not yet seen is news', () {
    UpdateErrorLog log(List<int> ids) => UpdateErrorLog(
      at: DateTime(2026),
      failures: [
        for (final id in ids)
          UpdateFailure(
            novelId: id,
            novelTitle: '$id',
            sourceId: 's',
            kind: UpdateErrorKind.timeout,
          ),
      ],
    );
    expect(hasUnseenUpdateFailures(log([1]), const {}), isTrue);
    expect(hasUnseenUpdateFailures(log([1]), const {1}), isFalse);
    expect(hasUnseenUpdateFailures(log([1, 2]), const {1}), isTrue);
    expect(hasUnseenUpdateFailures(log([]), const {}), isFalse);
  });
}
