// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Which novel a local rescan actually writes to.
//
// `_upsertNovel` used to trust the id returned by an upsert. SQLite does
// not advance `last_insert_rowid` on the DO UPDATE path, so on a rescan
// it handed back whatever was inserted LAST on that connection — some
// unrelated novel — and the `novelId == 0` guard only fired on a
// connection that had never inserted anything.
//
// WHY THE EXISTING SUITE DID NOT CATCH IT
// ---------------------------------------
// `local_library_test.dart` reports "All tests passed!" while printing
// three swallowed `SqliteException(787): FOREIGN KEY constraint failed`
// lines. Its "is idempotent" assertion holds precisely BECAUSE the
// rescan did nothing. Every novel in that file is created by the scan
// itself, so the stale rowid happens to point at the right row often
// enough to look fine.
//
// The trigger is an UNRELATED novel inserted after the local one — which
// is every real install, where browsing a source inserts rows constantly
// and the rescan runs on every AppLifecycleState.resumed.

import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:novel/core/database/database.dart';
import 'package:novel/features/downloads/data/local_chapter_store.dart';
import 'package:novel/features/local_source/data/local_library_service.dart';

void main() {
  late AppDatabase db;
  late Directory tmp;
  late LocalLibraryService service;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    tmp = Directory.systemTemp.createTempSync('waraq_local_identity_');
    service = LocalLibraryService(db: db, store: LocalChapterStore(tmp));
  });

  tearDown(() async {
    await db.close();
    if (tmp.existsSync()) tmp.deleteSync(recursive: true);
  });

  /// Writes `local/<title>/NN - name.txt`.
  void writeBook(String title, List<String> chapters) {
    final dir = Directory('${tmp.path}/local/$title')
      ..createSync(recursive: true);
    for (var i = 0; i < chapters.length; i++) {
      File('${dir.path}/0${i + 1} - ${chapters[i]}.txt')
        ..createSync()
        ..writeAsStringSync('Body of ${chapters[i]}.');
    }
  }

  /// A novel from some OTHER source, as browsing would create.
  Future<int> otherNovel(String url) => db
      .into(db.novels)
      .insert(
        NovelsCompanion.insert(
          sourceId: 'some-plugin',
          url: url,
          title: url,
          inLibrary: const Value(true),
        ),
      );

  Future<List<ChapterEntity>> chaptersOf(int novelId) =>
      (db.select(db.chapters)..where((t) => t.novelId.equals(novelId))).get();

  test(
    'a rescan writes to the LOCAL novel, not the last-inserted one',
    () async {
      writeBook('The Iron Vow', ['One', 'Two']);
      await service.scan();

      final local = await (db.select(
        db.novels,
      )..where((t) => t.sourceId.equals(kLocalSourceId))).getSingle();
      expect(await chaptersOf(local.id), hasLength(2));

      // Browsing happens: unrelated novels are inserted AFTER the local
      // one, so `last_insert_rowid` now points at one of them.
      final decoy = await otherNovel('https://x.test/decoy-a');
      await otherNovel('https://x.test/decoy-b');

      // Rescan — the case that runs on every app resume.
      writeBook('The Iron Vow', ['One', 'Two', 'Three']);
      await service.scan();

      expect(
        await chaptersOf(local.id),
        hasLength(3),
        reason: 'the new chapter did not reach the local novel',
      );
      expect(
        await chaptersOf(decoy),
        isEmpty,
        reason: "local chapters were grafted onto an unrelated novel",
      );
    },
  );

  test('a rescan does not delete an unrelated novel\'s chapters', () async {
    // `upsertChapters` PRUNES chapters the source no longer lists. Aimed
    // at the wrong novel, that deletes a real library novel's chapter
    // list outright.
    writeBook('The Iron Vow', ['One']);
    await service.scan();

    final victim = await otherNovel('https://x.test/victim');
    for (var i = 0; i < 3; i++) {
      await db
          .into(db.chapters)
          .insert(
            ChaptersCompanion.insert(
              novelId: victim,
              url: 'https://x.test/victim/$i',
              name: 'Real chapter $i',
            ),
          );
    }

    writeBook('The Iron Vow', ['One', 'Two']);
    await service.scan();

    expect(
      await chaptersOf(victim),
      hasLength(3),
      reason: "an unrelated novel's chapters were pruned by a local rescan",
    );
  });

  test('a rescan reports no swallowed database error', () async {
    // The original symptom: `scan()` catches everything, so a foreign-key
    // violation showed up only as the local library silently never
    // importing again.
    writeBook('The Iron Vow', ['One']);
    await service.scan();
    await otherNovel('https://x.test/decoy');

    writeBook('The Iron Vow', ['One', 'Two']);
    final result = await service.scan();

    expect(
      result.novels,
      greaterThan(0),
      reason: 'the rescan silently imported nothing',
    );
  });
}
