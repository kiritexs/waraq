// Database connection setup. Returns a QueryExecutor that lazily opens
// the SQLite file under the platform's app-documents directory.
//
// Used by `AppDatabase()` in production. Tests use `NativeDatabase.memory()`
// directly via `AppDatabase.forTesting(...)`.

import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Lazy connection. The DB file is opened on first query, not at app boot,
/// so cold-start time stays low.
QueryExecutor openAppDatabaseConnection() {
  return LazyDatabase(() async {
    final dir = await getApplicationDocumentsDirectory();
    final file = File(p.join(dir.path, 'novel.sqlite'));
    return NativeDatabase(file);
  });
}
