// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Automatic backup scheduling + rotation.
//
// Pins the behaviour that makes unattended backups safe:
//   - `off` never writes
//   - a run only happens once per interval, and the clock is driven by the
//     caller so this is deterministic (no sleeping)
//   - old copies are pruned to the keep-count, newest retained
//   - filenames sort chronologically as plain strings (that is what makes
//     "newest first" a name sort rather than a stat() of every file)
//   - a failure never throws at the caller — app start must not break

import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:novel/core/database/database.dart';

import '../../support/fake_chapter_store.dart';
import 'package:novel/core/settings/app_settings_service.dart';
import 'package:novel/features/backup/data/auto_backup_service.dart';
import 'package:novel/features/backup/data/backup_service.dart';
import 'package:novel/features/downloads/data/local_chapter_store.dart';
import 'package:novel/features/downloads/data/chapter_store.dart';
import 'package:path/path.dart' as p;

void main() {
  late AppDatabase db;
  late Directory tempDir;
  late AutoBackupService service;

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    tempDir = await Directory.systemTemp.createTemp('waraq_backup_test');
    service = AutoBackupService(
      backup: BackupService(db),
      settings: AppSettingsService(db),
      storeProvider: () async => LocalChapterStore(tempDir),
    );
  });

  tearDown(() async {
    await db.close();
    if (await tempDir.exists()) await tempDir.delete(recursive: true);
  });

  test('off by default and never writes', () async {
    expect(await service.getFrequency(), AutoBackupFrequency.off);
    expect(await service.runIfDue(), isNull);
    expect(await service.listBackups(), isEmpty);
  });

  test('runs once per interval, not on every launch', () async {
    await service.setFrequency(AutoBackupFrequency.daily);
    final t0 = DateTime(2026, 5, 1, 9);

    // First launch: nothing recorded yet, so it is due.
    expect(await service.runIfDue(now: t0), isNotNull);
    // Same day, a few launches later: not due.
    expect(
      await service.runIfDue(now: t0.add(const Duration(hours: 5))),
      isNull,
    );
    expect(await service.listBackups(), hasLength(1));

    // Next day: due again.
    expect(
      await service.runIfDue(now: t0.add(const Duration(days: 1, minutes: 1))),
      isNotNull,
    );
    expect(await service.listBackups(), hasLength(2));
  });

  test('weekly waits a full week', () async {
    await service.setFrequency(AutoBackupFrequency.weekly);
    final t0 = DateTime(2026, 5, 1);
    expect(await service.runIfDue(now: t0), isNotNull);
    expect(
      await service.runIfDue(now: t0.add(const Duration(days: 6))),
      isNull,
    );
    expect(
      await service.runIfDue(now: t0.add(const Duration(days: 7, seconds: 1))),
      isNotNull,
    );
  });

  test('prunes to the keep count, retaining the newest', () async {
    await service.setKeepCount(3);
    var t = DateTime(2026, 5, 1, 12);
    for (var i = 0; i < 6; i++) {
      await service.runNow(now: t);
      t = t.add(const Duration(days: 1));
    }
    final files = await service.listBackups();
    expect(files, hasLength(3));
    // Newest-first ordering, and the survivors are the last three days.
    final names = files.map(p.basename).toList();
    expect(names.first, contains('2026-05-06'));
    expect(names.last, contains('2026-05-04'));
  });

  test('backup file names sort chronologically as strings', () {
    final earlier = buildBackupFileName(DateTime(2026, 5, 9, 23, 59, 59));
    final later = buildBackupFileName(DateTime(2026, 5, 10, 0, 0, 0));
    expect(earlier.compareTo(later), lessThan(0));
    expect(later, endsWith('.$kBackupExtension'));
  });

  test('a write failure is swallowed, never thrown at app start', () async {
    final broken = AutoBackupService(
      backup: BackupService(db),
      settings: AppSettingsService(db),
      // A store whose writes always fail — the error must never escape.
      storeProvider: () async => _UnwritableStore(),
    );
    await broken.setFrequency(AutoBackupFrequency.daily);
    expect(await broken.runIfDue(now: DateTime(2026, 5, 1)), isNull);
    expect(await broken.listBackups(), isEmpty);
  });

  test('a written backup actually restores', () async {
    await db
        .into(db.novels)
        .insert(
          NovelsCompanion.insert(
            sourceId: 'src',
            url: '/n',
            title: 'Round Trip',
          ),
        );
    final locator = await service.runNow(now: DateTime(2026, 5, 1));
    expect(locator, isNotNull);

    final target = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(target.close);
    final summary = await BackupService(
      target,
    ).restoreFromBytes(await File(locator!).readAsBytes());
    expect(summary.novels, 1);
  });
}

/// A store whose writes always fail — proves a backup failure is
/// swallowed rather than thrown at app start. Everything else is
/// inherited, so a new `ChapterStore` member cannot break this file.
class _UnwritableStore extends FakeChapterStore {
  @override
  Future<String?> writeAuxFile(List<String> segments, List<int> bytes) async =>
      throw const FileSystemException('write refused');
}
