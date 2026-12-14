// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Two connections share the database file: the app's, and the one the
// background update job opens in its own Flutter engine. Each must WAIT
// for the other's lock instead of failing at once — a background write
// that throws SQLITE_BUSY is swallowed by the sweep, so the user simply
// never gets the update — and both run in WAL mode, so the app keeps
// reading while the job writes.

import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'package:novel/core/database/connection.dart';
import 'package:novel/core/database/database.dart';

void main() {
  late Directory dir;
  late File file;

  setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);
  setUp(() {
    dir = Directory.systemTemp.createTempSync('connection_');
    file = File(p.join(dir.path, 'novel.sqlite'));
  });
  tearDown(() {
    try {
      dir.deleteSync(recursive: true);
    } catch (_) {}
  });

  Future<AppDatabase> open() async {
    final db = AppDatabase.forTesting(openDatabaseFile(file));
    addTearDown(db.close);
    // Open it now: creating the schema from two connections at once is
    // not what this is about.
    await db.customSelect('SELECT 1').get();
    return db;
  }

  test('the database runs in WAL mode', () async {
    final db = await open();
    final row = await db.customSelect('PRAGMA journal_mode').getSingle();
    expect(row.read<String>('journal_mode'), 'wal');
  });

  test(
    'a write that meets the other connection\'s lock waits for it',
    () async {
      final app = await open();
      final job = await open();

      // The app holds a write open for a moment...
      final holding = Completer<void>();
      final appWrite = app.transaction(() async {
        await app.customStatement(
          "INSERT INTO app_settings (key, value) VALUES ('a', '1')",
        );
        holding.complete();
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await holding.future;

      // ...and the background job writes meanwhile. Without a busy
      // timeout this throws "database is locked" on the spot.
      await job.customStatement(
        "INSERT INTO app_settings (key, value) VALUES ('b', '2')",
      );
      await appWrite;

      final rows = await app.customSelect('SELECT key FROM app_settings').get();
      expect(rows.map((r) => r.read<String>('key')), containsAll(['a', 'b']));
    },
  );
}
