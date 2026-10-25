// Database connection setup. Returns a QueryExecutor that lazily opens
// the SQLite file in the app's private, unsynced folder (see
// `app_internal_storage.dart` — it used to live in Documents).
//
// Used by `AppDatabase()` in production. Tests use `NativeDatabase.memory()`
// directly via `AppDatabase.forTesting(...)`.

import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';

import '../storage/app_internal_storage.dart';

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
/// `readPool` stays at its default of 0 — a read pool would need WAL
/// enabled to help, and one background isolate is what this workload
/// needs. The path is resolved HERE, on the main isolate, because
/// path_provider is a platform channel; only the resulting file is
/// handed across. Resolving it also performs the one-time move out of
/// Documents, before anything has the file open.
QueryExecutor openAppDatabaseConnection() {
  return LazyDatabase(() async {
    final path = await appInternalPath(
      'novel.sqlite',
      sidecarSuffixes: kSqliteSidecars,
    );
    return NativeDatabase.createInBackground(File(path));
  });
}
