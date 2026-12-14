// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// The upgrade path real users take.
//
// `onUpgrade` is the only code in this app that NOBODY has ever run:
// every test and every fresh install goes through `onCreate`, which
// takes a completely different branch. A user upgrading from an older
// build is the first person to execute it, on their own library, with
// no way to undo it if it throws.
//
// HOW THIS WORKS, AND WHY NOT SCHEMA SNAPSHOTS
// --------------------------------------------
// The textbook approach is `drift_dev schema dump`, which writes a
// snapshot per version — but those had to be dumped WHILE each version
// was current, and they never were. Reconstructing them by hand would
// mean transcribing seven schemas and keeping the transcription honest.
//
// Instead this builds the current schema with drift itself, then
// SUBTRACTS what each version added and rewinds `user_version`. The
// definitions therefore come from the real schema rather than from a
// copy of it, and the only thing needing maintenance is the subtraction
// list — which is exactly what someone adding v8 should be made to
// think about.

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart' as raw;

import 'package:novel/core/database/database.dart';

/// What each schema version added, newest first. Rewinding to version
/// N means undoing everything above it.
const Map<int, List<String>> _addedByVersion = {
  9: ['ALTER TABLE plugin_repos DROP COLUMN localized_names'],
  8: ['DROP TABLE reading_positions'],
  7: [
    'ALTER TABLE novels DROP COLUMN fetch_interval',
    'ALTER TABLE novels DROP COLUMN next_update',
  ],
  6: ['ALTER TABLE novels DROP COLUMN chapter_prefs'],
  5: ['ALTER TABLE novels DROP COLUMN artist'],
  4: [
    'ALTER TABLE novels DROP COLUMN date_added_to_library',
    'ALTER TABLE chapters DROP COLUMN date_fetch',
  ],
  3: [], // indexes only; dropping them is not needed to test the upgrade
  2: ['DROP TABLE plugin_settings'],
};

void main() {
  late raw.Database handle;

  setUp(() => handle = raw.sqlite3.openInMemory());
  tearDown(() => handle.dispose());

  /// Builds the current schema, then rewinds it to [version].
  Future<void> buildAndRewindTo(int version) async {
    // Let drift create the real thing rather than transcribing it.
    final current = AppDatabase.forTesting(
      // Keep the raw handle alive across close/reopen — that round trip
      // IS the test.
      NativeDatabase.opened(handle, closeUnderlyingOnClose: false),
    );
    await current.customStatement('SELECT 1'); // force open + onCreate
    await current.close();

    for (final entry in _addedByVersion.entries) {
      if (entry.key <= version) continue;
      for (final statement in entry.value) {
        handle.execute(statement);
      }
    }
    handle.execute('PRAGMA user_version = $version');
  }

  /// Re-opens over the same handle, running `onUpgrade`.
  Future<AppDatabase> reopen() async {
    final db = AppDatabase.forTesting(
      // Keep the raw handle alive across close/reopen — that round trip
      // IS the test.
      NativeDatabase.opened(handle, closeUnderlyingOnClose: false),
    );
    await db.customStatement('SELECT 1');
    return db;
  }

  Set<String> columnsOf(String table) => {
    for (final row in handle.select('PRAGMA table_info($table)'))
      row['name'] as String,
  };

  /// The schema version the app is at now.
  final current = AppDatabase.forTesting(NativeDatabase.memory()).schemaVersion;

  for (final from in [1, 2, 3, 4, 5, 6, 7, 8]) {
    test(
      'a v$from database upgrades to v${AppDatabase.forTesting(NativeDatabase.memory()).schemaVersion}',
      () async {
        await buildAndRewindTo(from);
        final db = await reopen();
        addTearDown(db.close);

        // Every column the current schema expects has to be there, or the
        // first query after the upgrade fails on a live user's device.
        expect(
          columnsOf('novels'),
          containsAll([
            'date_added_to_library',
            'artist',
            'chapter_prefs',
            'fetch_interval',
            'next_update',
          ]),
          reason: 'v$from -> current left novels incomplete',
        );
        expect(columnsOf('chapters'), contains('date_fetch'));
        expect(
          columnsOf('plugin_repos'),
          contains('localized_names'),
          reason: 'v$from -> current left plugin_repos without names',
        );
        expect(
          handle
              .select(
                "SELECT name FROM sqlite_master WHERE type='table' "
                "AND name='plugin_settings'",
              )
              .isNotEmpty,
          isTrue,
          reason: 'plugin_settings was never created',
        );
        expect(
          handle
              .select(
                "SELECT name FROM sqlite_master WHERE type='table' "
                "AND name='reading_positions'",
              )
              .isNotEmpty,
          isTrue,
          reason: 'reading_positions was never created',
        );
        expect(
          handle.select('PRAGMA user_version').first['user_version'],
          current,
        );
      },
    );
  }

  test('a library survives the upgrade with its data intact', () async {
    // The migration must not be destructive. Columns are added; nothing
    // that was there is allowed to go missing.
    await buildAndRewindTo(1);
    handle.execute(
      "INSERT INTO novels (source_id, url, title, in_library) "
      "VALUES ('src', 'https://x.test/n', 'The Iron Vow', 1)",
    );
    final novelId = handle.lastInsertRowId;
    handle.execute(
      "INSERT INTO chapters (novel_id, url, name, is_read) "
      "VALUES ($novelId, 'https://x.test/n/1', 'Chapter 1', 1)",
    );

    final db = await reopen();
    addTearDown(db.close);

    final novel = await db.select(db.novels).getSingle();
    expect(novel.title, 'The Iron Vow');
    expect(novel.inLibrary, isTrue);
    final chapter = await db.select(db.chapters).getSingle();
    expect(chapter.name, 'Chapter 1');
    expect(
      chapter.isRead,
      isTrue,
      reason: 'reading progress was lost in the upgrade',
    );
  });

  test('v8 -> v9 keeps every repository the user added', () async {
    // The step touches plugin_repos: what is there must come through
    // whole, with no names yet — the next sync fills them.
    await buildAndRewindTo(8);
    handle.execute(
      "INSERT INTO plugin_repos (name, url, enabled) "
      "VALUES ('Novel', 'http://192.168.1.10:8080/index.min.json', 1)",
    );

    final db = await reopen();
    addTearDown(db.close);

    final repo = await db.select(db.pluginRepos).getSingle();
    expect(repo.name, 'Novel');
    expect(repo.url, 'http://192.168.1.10:8080/index.min.json');
    expect(repo.enabled, isTrue);
    expect(repo.localizedNames, isNull);
  });

  test('the v4 backfill gives existing library novels a start date', () async {
    // `dateAddedToLibrary` drives the Updates feed's delta. Left null
    // for novels that predate it, every one of them would read as
    // "added just now".
    await buildAndRewindTo(1);
    handle.execute(
      "INSERT INTO novels (source_id, url, title, in_library) "
      "VALUES ('src', 'https://x.test/n', 'Old Novel', 1)",
    );

    final db = await reopen();
    addTearDown(db.close);
    final novel = await db.select(db.novels).getSingle();
    expect(
      novel.dateAddedToLibrary,
      isNotNull,
      reason: 'pre-existing library novels were not backfilled',
    );
  });

  test('upgrading twice is a no-op', () async {
    // Reopening an already-current database must not re-run anything.
    await buildAndRewindTo(1);
    final first = await reopen();
    await first.close();
    final second = await reopen();
    addTearDown(second.close);
    expect(handle.select('PRAGMA user_version').first['user_version'], current);
  });

  test('foreign keys are on after an upgrade, not just after create', () async {
    await buildAndRewindTo(1);
    final db = await reopen();
    addTearDown(db.close);
    expect(
      handle.select('PRAGMA foreign_keys').first.values.first,
      1,
      reason: 'the cascade the download queue relies on would be off',
    );
  });
}
