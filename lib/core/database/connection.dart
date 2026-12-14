// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Database connection setup. Returns a QueryExecutor that lazily opens
// the SQLite file in the app's private, unsynced folder (see
// `app_internal_storage.dart` — it used to live in Documents).
//
// Used by `AppDatabase()` in production. Tests use `NativeDatabase.memory()`
// directly via `AppDatabase.forTesting(...)`.

import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:sqlite3/sqlite3.dart' show Database;

import '../storage/app_internal_storage.dart';
import '../utils/logger.dart';

/// Lazy connection. The DB file is opened on first query, not at app boot,
/// so cold-start time stays low.
///
/// The database runs on a BACKGROUND ISOLATE. Drift's API is async in
/// shape, but a plain `NativeDatabase` executes sqlite on whichever
/// isolate called it — so `await db.select(...)` does not hand control
/// back to the framework, it blocks rendering for the query's full
/// duration. Measured on this schema: during a 2.4 s query the calling
/// isolate ran 0 of ~2400 one-millisecond timer ticks; through a
/// background isolate it ran 2342. The app is frozen in the first case
/// and merely busy in the second.
///
/// The trade is ~0.35 ms of message-passing per query (504 us → 859 us
/// on a trivial read), which is real: backup RESTORE does three
/// round-trips per history entry, so a large restore gets slower in
/// wall-clock. It stops freezing the UI while it happens, which for a
/// rare user-initiated job is the better half of the deal.
///
/// `readPool` stays at its default of 0: one background isolate is what
/// this workload needs. The path is resolved HERE, on the main isolate, because
/// path_provider is a platform channel; only the resulting file is
/// handed across. Resolving it also performs the one-time move out of
/// Documents, before anything has the file open.
QueryExecutor openAppDatabaseConnection() {
  return LazyDatabase(() async {
    final path = await appInternalPath(
      'novel.sqlite',
      sidecarSuffixes: kSqliteSidecars,
    );
    return openDatabaseFile(File(path));
  });
}

/// The file half of [openAppDatabaseConnection], split out so a test can
/// open two real connections to one file, the way the app and the
/// background update job do.
@visibleForTesting
QueryExecutor openDatabaseFile(File file) =>
    NativeDatabase.createInBackground(file, setup: configureConnection);

/// Runs on EVERY connection to the file, on the isolate that owns it,
/// before drift touches it. There are two: the app's, and the one the
/// background update job opens in its own engine — possibly while the
/// app is in the middle of a write.
void configureConnection(Database db) {
  // Wait for the other connection's lock instead of failing at once.
  // Without this a write that meets it throws SQLITE_BUSY immediately,
  // and the background sweep swallows the error: the user simply never
  // gets the update. Five seconds covers ordinary writes; a large restore
  // can outlast it, and then the sweep fails as it did before and the
  // next scheduled run catches up.
  db.execute('PRAGMA busy_timeout = 5000');
  // Write-ahead logging: readers and the writer stop blocking each other,
  // so the app keeps reading while the background job writes. The mode
  // is stored in the file, so after the first switch this is a no-op.
  // Switching needs a moment alone with the file; if the other
  // connection has it, staying in the old mode for one more launch beats
  // failing to open the library at all.
  try {
    db.execute('PRAGMA journal_mode = WAL');
  } on SqliteException catch (e) {
    log.w('[db] WAL switch deferred to the next open: $e');
  }
}
