// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Automatic, unattended backups.
//
// WHY IT RUNS ON APP START RATHER THAN A BACKGROUND JOB
// ----------------------------------------------------
// A true OS background job (WorkManager / BGTaskScheduler) needs a native
// plugin on both platforms and still gets throttled aggressively — and on
// the Xiaomi/MIUI-class devices this app targets it is frequently killed
// outright. A data backup is small (KB) and only useful relative to the
// last time the app was USED, so "check on launch, write if the interval
// has elapsed" gives essentially the same protection with none of the
// platform surface. If the app never opens, nothing changed worth saving.
//
// WHERE IT WRITES
// ---------------
// Into `backups/` inside the USER-CHOSEN storage folder — the same place
// downloaded chapters go. That is what makes an automatic backup worth
// having at all: an app-internal backup is deleted along with the app on
// uninstall, so it would protect against in-app data loss but NOT against
// the thing people actually mean by "backup". Writing into the chosen
// folder survives uninstall and is visible in any file manager.
//
// Consequence: on Android nothing is written until the user picks a folder
// (there is no writable, user-visible default there). That is reported as
// a no-op rather than silently writing somewhere useless — a file that
// looks like a backup but dies with the app is worse than none.

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/settings/app_settings_service.dart';
import '../../../core/utils/logger.dart';
import '../../downloads/data/chapter_store.dart';
import '../../downloads/data/storage_location_service.dart';
import 'backup_service.dart';

/// How often an automatic backup runs.
enum AutoBackupFrequency {
  off,
  daily,
  weekly;

  Duration? get interval => switch (this) {
    AutoBackupFrequency.off => null,
    AutoBackupFrequency.daily => const Duration(days: 1),
    AutoBackupFrequency.weekly => const Duration(days: 7),
  };

  static AutoBackupFrequency fromKey(String? key) => AutoBackupFrequency.values
      .firstWhere((f) => f.name == key, orElse: () => AutoBackupFrequency.off);
}

/// Settings keys owned by the backup feature.
class BackupSettingKeys {
  BackupSettingKeys._();
  static const String frequency = 'backup_auto_frequency';
  static const String lastRunAt = 'backup_auto_last_run_at';
  static const String keepCount = 'backup_auto_keep_count';
}

/// Resolves the active store. Injected so tests can hand in a
/// `LocalChapterStore` over a temp directory.
typedef BackupStoreProvider = Future<ChapterStore> Function();

class AutoBackupService {
  AutoBackupService({
    required BackupService backup,
    required AppSettingsService settings,
    required BackupStoreProvider storeProvider,
  }) : _backup = backup,
       _settings = settings,
       _storeProvider = storeProvider;

  final BackupService _backup;
  final AppSettingsService _settings;
  final BackupStoreProvider _storeProvider;

  /// Default number of rotating copies kept. Small files, so keeping a
  /// few costs almost nothing and protects against "the corruption was
  /// already in yesterday's backup".
  static const int defaultKeepCount = 5;

  Future<AutoBackupFrequency> getFrequency() async =>
      AutoBackupFrequency.fromKey(
        await _settings.get(BackupSettingKeys.frequency),
      );

  Future<void> setFrequency(AutoBackupFrequency f) =>
      _settings.set(BackupSettingKeys.frequency, f.name);

  Future<int> getKeepCount() async {
    final raw = await _settings.get(BackupSettingKeys.keepCount);
    return int.tryParse(raw ?? '') ?? defaultKeepCount;
  }

  Future<void> setKeepCount(int n) =>
      _settings.set(BackupSettingKeys.keepCount, '$n');

  Future<DateTime?> getLastRunAt() async {
    final raw = await _settings.get(BackupSettingKeys.lastRunAt);
    return raw == null ? null : DateTime.tryParse(raw);
  }

  /// Existing automatic backups, newest first. Locators are file paths on
  /// desktop/iOS and `content://` URIs on Android.
  Future<List<String>> listBackups() async {
    try {
      final store = await _storeProvider();
      if (!store.isReady) return const [];
      final all = await store.listAux(kBackupsDirName);
      final backups = all
          .where((l) => l.endsWith('.$kBackupExtension'))
          .toList();
      // Names are timestamped, so a reverse name sort is newest-first.
      backups.sort((a, b) => b.compareTo(a));
      return backups;
    } catch (e) {
      log.w('[backup] could not list backups: $e');
      return const [];
    }
  }

  /// Runs a backup if the configured interval has elapsed. Safe to call on
  /// every app start; returns the locator written, or null when it was not
  /// due (or the feature is off, or no folder is chosen).
  Future<String?> runIfDue({DateTime? now}) async {
    final frequency = await getFrequency();
    final interval = frequency.interval;
    if (interval == null) return null;

    final at = now ?? DateTime.now();
    final last = await getLastRunAt();
    if (last != null && at.difference(last) < interval) return null;

    return runNow(now: at);
  }

  /// Writes a backup immediately and prunes old copies. Best-effort: a
  /// failure is logged and swallowed so a broken backup can never stop the
  /// app from starting.
  Future<String?> runNow({DateTime? now}) async {
    final at = now ?? DateTime.now();
    try {
      final store = await _storeProvider();
      if (!store.isReady) {
        log.w('[backup] skipped — no storage folder chosen');
        return null;
      }
      final bytes = await _backup.exportToBytes();
      final locator = await store.writeAuxFile([
        kBackupsDirName,
        buildBackupFileName(at),
      ], bytes);
      if (locator == null) return null;

      await _settings.set(BackupSettingKeys.lastRunAt, at.toIso8601String());
      await _prune();
      log.d('[backup] wrote $locator (${bytes.length} B)');
      return locator;
    } catch (e) {
      log.w('[backup] automatic backup failed: $e');
      return null;
    }
  }

  /// Deletes all but the newest [getKeepCount] backups.
  Future<void> _prune() async {
    try {
      final keep = await getKeepCount();
      final files = await listBackups();
      if (files.length <= keep) return;
      final store = await _storeProvider();
      for (final locator in files.sublist(keep)) {
        // A locked/removed file just stays; not worth failing the backup.
        await store.deleteAux(locator);
      }
    } catch (e) {
      log.w('[backup] prune failed: $e');
    }
  }
}

/// `waraq-backup-2026-05-29-143500.waraq` — sorts chronologically as a
/// string, which is what makes newest-first a plain name sort.
String buildBackupFileName(DateTime at) {
  String two(int v) => v.toString().padLeft(2, '0');
  final stamp =
      '${at.year}-${two(at.month)}-${two(at.day)}'
      '-${two(at.hour)}${two(at.minute)}${two(at.second)}';
  return 'waraq-backup-$stamp.$kBackupExtension';
}

final autoBackupServiceProvider = Provider<AutoBackupService>((ref) {
  return AutoBackupService(
    backup: ref.watch(backupServiceProvider),
    settings: ref.watch(appSettingsServiceProvider),
    storeProvider: () => ref.read(chapterStoreProvider.future),
  );
});
