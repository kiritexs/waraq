// Which settings describe the USER and which describe THIS DEVICE.
//
// A backup carries the user. Anything that describes the device it was
// made on is a different thing wearing the same shape — a row in
// `app_settings` — and restoring it hands a fresh install a fact that
// was never true there.
//
// Every entry below was found the same way: something worked correctly
// until a backup was restored onto it.

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:novel/core/database/database.dart';
import 'package:novel/core/security/app_lock_service.dart';
import 'package:novel/core/settings/app_settings_service.dart';
import 'package:novel/features/backup/data/backup_service.dart';

void main() {
  late AppDatabase db;
  late AppSettingsService settings;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    settings = AppSettingsService(db);
  });
  tearDown(() => db.close());

  /// Every key that must never cross a device boundary, with the damage
  /// it does when it is allowed to.
  const deviceLocal = {
    'storage_root': 'an Android tree URI on a desktop points at nothing',
    'sources_failing': 'a stale "not responding" verdict from another network',
    'plugin_trusted_versions':
        'a hash of code that is not on this device — the source then '
        'refuses to run',
    'downloads_last_reindex_at':
        'reads as "scanned recently" and suppresses the scan that '
        're-attaches downloads',
    'updates_last_refreshed_at': 'a watermark from a sweep that never ran here',
    'updates_previous_refreshed_at': 'the same, for the NEW markers',
    'security_app_lock_mode':
        'locks a device that has no enrolled credential, permanently',
  };

  test('the device-local set covers all of them', () {
    for (final entry in deviceLocal.entries) {
      expect(
        kDeviceLocalSettingKeys,
        contains(entry.key),
        reason: '${entry.key}: ${entry.value}',
      );
    }
  });

  test('none of them is exported', () async {
    for (final key in deviceLocal.keys) {
      await settings.set(key, 'x');
    }
    await settings.set('reader_font_size', '18');

    final exported =
        ((await BackupService(db).buildBackupJson())['settings'] as Map).keys
            .toSet();

    expect(
      exported,
      contains('reader_font_size'),
      reason: 'a real preference stopped travelling',
    );
    for (final key in deviceLocal.keys) {
      expect(exported, isNot(contains(key)), reason: key);
    }
  });

  test('none of them is imported, even from an older backup', () async {
    // Backups written before these were classified still carry them.
    await BackupService(db).restoreFromJson({
      'version': 1,
      'novels': <dynamic>[],
      'settings': {
        for (final key in deviceLocal.keys) key: 'from-the-other-device',
        'reader_font_size': '22',
      },
    });

    for (final key in deviceLocal.keys) {
      expect(await settings.get(key), isNull, reason: key);
    }
    expect(
      await settings.get('reader_font_size'),
      '22',
      reason: 'the real preference was dropped with them',
    );
  });

  test('a restore cannot turn the app lock ON', () async {
    // The severe one: the Settings toggle is gated on the device being
    // able to authenticate, and a restore does not go through Settings.
    await BackupService(db).restoreFromJson({
      'version': 1,
      'novels': <dynamic>[],
      'settings': {'security_app_lock_mode': 'immediately'},
    });
    expect(await settings.getAppLockMode(), AppLockMode.never);
  });

  test('a restore cannot suppress the download reindex', () async {
    await BackupService(db).restoreFromJson({
      'version': 1,
      'novels': <dynamic>[],
      'settings': {
        'downloads_last_reindex_at': DateTime.now().toIso8601String(),
      },
    });
    expect(
      await settings.getLastReindexAt(),
      isNull,
      reason: 'the first reindex after a restore was skipped',
    );
  });
}
