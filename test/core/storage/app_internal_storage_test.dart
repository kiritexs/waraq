// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// App-internal files move out of the user's Documents folder — without
// ever losing what was there.
//
// The database, the cookie jar, cached covers and plugin icons all used
// to live in `getApplicationDocumentsDirectory()`. On Windows and Linux
// that is `~/Documents`: with OneDrive Known Folder Backup the OPEN SQLite
// file gets uploaded and can be dehydrated or locked under the app, and
// the cookie jar — which holds `cf_clearance`, a live session credential —
// syncs to the cloud. On iOS the Files app shows `novel.sqlite` outright.
//
// Moving them is a data migration, so the property that matters most is
// the failure case: whatever happens, the user must never end up with an
// empty library while their real one sits in the old folder.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'package:novel/core/storage/app_internal_storage.dart';

void main() {
  late Directory root;
  late Directory legacy;
  late Directory target;

  setUp(() {
    root = Directory.systemTemp.createTempSync('internal_storage_');
    legacy = Directory(p.join(root.path, 'Documents'))..createSync();
    target = Directory(p.join(root.path, 'Support'))..createSync();
  });
  tearDown(() {
    if (root.existsSync()) root.deleteSync(recursive: true);
  });

  Future<String> resolve(String name, {List<String> sidecars = const []}) =>
      resolveInternalPath(
        name,
        legacyRoot: legacy,
        targetRoot: target,
        sidecarSuffixes: sidecars,
      );

  test(
    'a fresh install uses the new location and touches nothing old',
    () async {
      final path = await resolve('novel.sqlite');
      expect(path, p.join(target.path, 'novel.sqlite'));
      expect(legacy.listSync(), isEmpty);
    },
  );

  test('an existing database is MOVED, byte for byte', () async {
    final bytes = List<int>.generate(4096, (i) => i % 251);
    File(p.join(legacy.path, 'novel.sqlite')).writeAsBytesSync(bytes);

    final path = await resolve('novel.sqlite');

    expect(path, p.join(target.path, 'novel.sqlite'));
    expect(File(path).readAsBytesSync(), bytes);
    expect(
      File(p.join(legacy.path, 'novel.sqlite')).existsSync(),
      isFalse,
      reason: 'the database is still in the synced Documents folder',
    );
  });

  test('SQLite sidecars travel WITH the database', () async {
    // A `-journal` left by a crash mid-transaction is part of the
    // database's state: leave it behind and the next open sees a
    // database that does not match its own rollback journal.
    File(p.join(legacy.path, 'novel.sqlite')).writeAsStringSync('main');
    File(p.join(legacy.path, 'novel.sqlite-journal')).writeAsStringSync('j');
    File(p.join(legacy.path, 'novel.sqlite-wal')).writeAsStringSync('w');

    await resolve('novel.sqlite', sidecars: kSqliteSidecars);

    expect(
      File(p.join(target.path, 'novel.sqlite-journal')).readAsStringSync(),
      'j',
    );
    expect(
      File(p.join(target.path, 'novel.sqlite-wal')).readAsStringSync(),
      'w',
    );
    expect(legacy.listSync(), isEmpty);
  });

  test(
    'if the database itself fails to move, its sidecars are PUT BACK',
    () async {
      // Sidecars go first. If the main file then cannot move — another
      // running copy of the app holding it open — the fallback reopens the
      // OLD path, and it must find its rollback journal still beside it.
      debugMoveOverride = (from, to) async {
        if (from.endsWith('novel.sqlite')) {
          throw FileSystemException('in use by another process', from);
        }
        await File(from).rename(to);
      };
      addTearDown(() => debugMoveOverride = null);
      File(p.join(legacy.path, 'novel.sqlite')).writeAsStringSync('main');
      File(p.join(legacy.path, 'novel.sqlite-journal')).writeAsStringSync('j');

      final path = await resolve('novel.sqlite', sidecars: kSqliteSidecars);

      expect(path, p.join(legacy.path, 'novel.sqlite'));
      expect(
        File(p.join(legacy.path, 'novel.sqlite-journal')).readAsStringSync(),
        'j',
        reason: 'the journal was stranded away from its database',
      );
      expect(target.listSync(), isEmpty);
    },
  );

  test(
    'an orphaned sidecar at the target is cleared before the move',
    () async {
      // No database at the target, so a journal there belongs to nothing.
      // Left in place, SQLite would replay it into the arriving database.
      File(p.join(legacy.path, 'novel.sqlite')).writeAsStringSync('main');
      File(
        p.join(target.path, 'novel.sqlite-journal'),
      ).writeAsStringSync('stale');

      await resolve('novel.sqlite', sidecars: kSqliteSidecars);

      expect(
        File(p.join(target.path, 'novel.sqlite')).readAsStringSync(),
        'main',
      );
      expect(
        File(p.join(target.path, 'novel.sqlite-journal')).existsSync(),
        isFalse,
      );
    },
  );

  test('a directory (the cookie jar) moves with its contents', () async {
    final jar = Directory(p.join(legacy.path, 'cookies'))..createSync();
    File(p.join(jar.path, 'ie0_ps')).writeAsStringSync('cf_clearance=abc');
    Directory(p.join(jar.path, 'nested')).createSync();
    File(p.join(jar.path, 'nested', 'x')).writeAsStringSync('y');

    final path = await resolve('cookies');

    expect(path, p.join(target.path, 'cookies'));
    expect(File(p.join(path, 'ie0_ps')).readAsStringSync(), 'cf_clearance=abc');
    expect(File(p.join(path, 'nested', 'x')).readAsStringSync(), 'y');
    expect(
      Directory(p.join(legacy.path, 'cookies')).existsSync(),
      isFalse,
      reason: 'a live session credential was left in the synced folder',
    );
  });

  test(
    'when BOTH exist the new location wins and the old is left alone',
    () async {
      // Never clobber: the target was written by THIS version, so it is
      // the newer of the two.
      File(p.join(legacy.path, 'novel.sqlite')).writeAsStringSync('old');
      File(p.join(target.path, 'novel.sqlite')).writeAsStringSync('new');

      final path = await resolve('novel.sqlite');

      expect(File(path).readAsStringSync(), 'new');
      expect(
        File(p.join(legacy.path, 'novel.sqlite')).readAsStringSync(),
        'old',
      );
    },
  );

  test(
    'if the move FAILS, the old location is used — never an empty one',
    () async {
      // The case that matters. Make the target unusable: a FILE where the
      // directory should be, so nothing can be created inside it.
      File(p.join(legacy.path, 'novel.sqlite')).writeAsStringSync('library');
      target.deleteSync();
      File(target.path).writeAsStringSync('not a directory');

      final path = await resolve('novel.sqlite');

      expect(
        path,
        p.join(legacy.path, 'novel.sqlite'),
        reason: 'a failed move must fall back to where the data still is',
      );
      expect(File(path).readAsStringSync(), 'library');
    },
  );

  test('two racing first launches both end up on the MOVED database', () async {
    // The app and the background update job run in the same process on
    // Android and can both reach the move on the first launch after an
    // upgrade. Stage the overlap: the second launch gets to the journal
    // just after the first moved it, while the first is still moving the
    // database itself. Without the lock the second gives up there and
    // falls back to a legacy path that is empty a moment later.
    var sidecarMoves = 0;
    debugMoveOverride = (from, to) async {
      final delay = from.endsWith('novel.sqlite')
          ? 200
          : (sidecarMoves++ == 0 ? 10 : 60);
      await Future<void>.delayed(Duration(milliseconds: delay));
      await File(from).rename(to);
    };
    addTearDown(() => debugMoveOverride = null);
    File(p.join(legacy.path, 'novel.sqlite')).writeAsStringSync('library');
    File(p.join(legacy.path, 'novel.sqlite-journal')).writeAsStringSync('j');

    final paths = await Future.wait([
      resolve('novel.sqlite', sidecars: kSqliteSidecars),
      resolve('novel.sqlite', sidecars: kSqliteSidecars),
    ]);

    final moved = p.join(target.path, 'novel.sqlite');
    expect(paths, [moved, moved]);
    expect(File(moved).readAsStringSync(), 'library');
    expect(
      File('$moved-journal').readAsStringSync(),
      'j',
      reason: 'the journal must end up beside the database it belongs to',
    );
  });

  test('the cross-volume path (copy, verify, delete) works too', () async {
    // `rename` cannot cross volumes, and OneDrive can redirect Documents
    // onto another drive. Force the copy fallback.
    debugForceCopyFallback = true;
    addTearDown(() => debugForceCopyFallback = false);
    final bytes = List<int>.generate(10000, (i) => (i * 7) % 256);
    File(p.join(legacy.path, 'novel.sqlite')).writeAsBytesSync(bytes);
    final jar = Directory(p.join(legacy.path, 'cookies'))..createSync();
    File(p.join(jar.path, 'c')).writeAsStringSync('v');

    final db = await resolve('novel.sqlite');
    final cookies = await resolve('cookies');

    expect(File(db).readAsBytesSync(), bytes);
    expect(File(p.join(cookies, 'c')).readAsStringSync(), 'v');
    expect(legacy.listSync(), isEmpty);
  });
}
