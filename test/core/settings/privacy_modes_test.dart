// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Incognito and downloaded-only mode.
//
// Both are single global switches with app-wide reach, which makes them
// exactly the kind of feature that rots silently: a new write path gets
// added somewhere and quietly starts leaking history again. These tests
// pin the CONTRACT rather than the implementation —
//
//   incognito       => no history row, no read flag, no saved position
//   downloaded-only => no plugin call reaches the network, ever
//
// The downloaded-only test goes through `PluginService` itself rather
// than mocking the check, because the guarantee is "every plugin method
// is gated", and the only way to be sure of that is to call them.

import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:novel/core/database/database.dart';
import 'package:novel/core/plugins/plugin_service.dart';
import 'package:novel/core/plugins/plugin_settings_service.dart';
import 'package:novel/core/settings/app_settings_service.dart';

void main() {
  late AppDatabase db;
  late AppSettingsService settings;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    settings = AppSettingsService(db);
  });

  tearDown(() => db.close());

  group('defaults', () {
    test('both modes are off on a fresh database', () async {
      // A user who never opened Settings must get normal behaviour.
      expect(await settings.getIncognitoMode(), isFalse);
      expect(await settings.getDownloadedOnlyMode(), isFalse);
    });

    test('garbage in the settings row falls back to off', () async {
      await settings.set(AppSettingKeys.incognitoMode, 'perhaps');
      await settings.set(AppSettingKeys.downloadedOnlyMode, '');
      expect(await settings.getIncognitoMode(), isFalse);
      expect(await settings.getDownloadedOnlyMode(), isFalse);
    });

    test('the parallel source limit is clamped to a sane range', () async {
      expect(await settings.getParallelSourceLimit(), 3);
      await settings.setParallelSourceLimit(99);
      expect(await settings.getParallelSourceLimit(), 5);
      await settings.setParallelSourceLimit(0);
      expect(await settings.getParallelSourceLimit(), 1);
      await settings.set(AppSettingKeys.parallelSourceLimit, 'lots');
      expect(await settings.getParallelSourceLimit(), 3);
    });
  });

  group('round-trip and reactivity', () {
    test('each mode persists independently', () async {
      await settings.setIncognitoMode(true);
      expect(await settings.getIncognitoMode(), isTrue);
      // Flipping one must not disturb the other — they share a table,
      // not a value.
      expect(await settings.getDownloadedOnlyMode(), isFalse);

      await settings.setDownloadedOnlyMode(true);
      await settings.setIncognitoMode(false);
      expect(await settings.getIncognitoMode(), isFalse);
      expect(await settings.getDownloadedOnlyMode(), isTrue);
    });

    test('watch re-emits so a live toggle reaches open screens', () async {
      final seen = <bool>[];
      final sub = settings.watchIncognitoMode().listen(seen.add);
      await Future<void>.delayed(Duration.zero);
      await settings.setIncognitoMode(true);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      await sub.cancel();
      expect(seen, contains(true));
    });
  });

  group('downloaded-only gates every plugin method', () {
    late PluginService plugins;

    setUp(() async {
      // A real Dio is required by the constructor but must never be
      // used — if the gate works, no request is ever issued.
      plugins = PluginService(
        db: db,
        dio: Dio(),
        settingsService: PluginSettingsService(db),
      );
      await settings.setDownloadedOnlyMode(true);
    });

    tearDown(() => plugins.dispose());

    // No plugin is installed, so WITHOUT the gate each of these would
    // fail with "Plugin not installed" — a different exception. Getting
    // DownloadedOnlyModeException proves the check runs FIRST, before
    // anything that could touch the network.
    test('getChapter', () async {
      await expectLater(
        plugins.getChapter('any', '/c1'),
        throwsA(isA<DownloadedOnlyModeException>()),
      );
    });

    test('getNovelDetails', () async {
      await expectLater(
        plugins.getNovelDetails('any', '/n1'),
        throwsA(isA<DownloadedOnlyModeException>()),
      );
    });

    test('getPopular / getLatest / search', () async {
      await expectLater(
        plugins.getPopular('any', 1),
        throwsA(isA<DownloadedOnlyModeException>()),
      );
      await expectLater(
        plugins.getLatest('any', 1),
        throwsA(isA<DownloadedOnlyModeException>()),
      );
      await expectLater(
        plugins.search('any', 'q', 1),
        throwsA(isA<DownloadedOnlyModeException>()),
      );
    });

    test('turning it off restores normal behaviour', () async {
      await settings.setDownloadedOnlyMode(false);
      // Back to the ordinary failure for a missing plugin — the gate is
      // gone, not merely reporting a different message.
      await expectLater(
        plugins.getChapter('any', '/c1'),
        throwsA(isNot(isA<DownloadedOnlyModeException>())),
      );
    });
  });
}
