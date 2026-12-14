// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Restore has to stay BULK, not row-by-row.
//
// This is a regression test for a real bug: restoring a backup on a
// fresh install showed a spinner that never finished. Nothing threw —
// the restore was issuing roughly three database round-trips PER
// CHAPTER, and since 02a0706 moved the database onto a background
// isolate, each of those is an inter-isolate message. Tens of thousands
// of them saturated the UI isolate's event loop, so the spinner froze
// and the restore took minutes. Measured at 22,500 chapters against a
// background-isolate database: 19.6 s before, 1.8 s after.
//
// Timing is the symptom, not the property — a benchmark here would be
// flaky on CI and would pass on a fast machine even if the row-by-row
// shape came back. So this counts EXECUTOR CALLS instead, which is the
// thing that actually costs a round-trip, and asserts the count does
// not grow with the number of chapters.

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:novel/core/database/database.dart';
import 'package:novel/features/backup/data/backup_service.dart';

/// Counts every statement the database actually sends to sqlite.
///
/// A `batch` arrives as ONE `runBatched` no matter how many rows it
/// carries — which is exactly the distinction this test exists to
/// police.
class _CountingInterceptor extends QueryInterceptor {
  int calls = 0;

  @override
  Future<List<Map<String, Object?>>> runSelect(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) {
    calls++;
    return super.runSelect(executor, statement, args);
  }

  @override
  Future<int> runInsert(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) {
    calls++;
    return super.runInsert(executor, statement, args);
  }

  @override
  Future<int> runUpdate(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) {
    calls++;
    return super.runUpdate(executor, statement, args);
  }

  @override
  Future<int> runDelete(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) {
    calls++;
    return super.runDelete(executor, statement, args);
  }

  @override
  Future<void> runBatched(
    QueryExecutor executor,
    BatchedStatements statements,
  ) {
    calls++;
    return super.runBatched(executor, statements);
  }
}

Map<String, dynamic> _backup({required int novels, required int chapters}) {
  final now = DateTime.now();
  return {
    'formatVersion': 1,
    'novels': [
      for (var n = 0; n < novels; n++)
        {
          'sourceId': 'src',
          'url': '/novel/$n',
          'title': 'Novel $n',
          'inLibrary': true,
          'chapters': [
            for (var c = 0; c < chapters; c++)
              {
                'url': '/novel/$n/ch$c',
                'name': 'Chapter $c',
                'chapterNumber': c.toDouble(),
                'isRead': c.isEven,
              },
          ],
        },
    ],
    'history': [
      for (var n = 0; n < novels; n++)
        {
          'sourceId': 'src',
          'novelUrl': '/novel/$n',
          'chapterUrl': '/novel/$n/ch0',
          'readAt': now.toIso8601String(),
        },
    ],
  };
}

/// Restores [backup] into a fresh database and reports the round-trips.
Future<({int calls, RestoreSummary summary})> _restore(
  Map<String, dynamic> backup,
) async {
  final counter = _CountingInterceptor();
  final db = AppDatabase.forTesting(
    NativeDatabase.memory().interceptWith(counter),
  );
  addTearDown(db.close);
  // Opening the database runs the migration, and those statements are
  // not what this test is about.
  await db.select(db.novels).get();
  counter.calls = 0;
  final summary = await BackupService(db).restoreFromJson(backup);
  return (calls: counter.calls, summary: summary);
}

void main() {
  test('round-trips do not grow with the chapter count', () async {
    // Same novel count, 20x the chapters. Row-by-row, the second
    // restore cost ~20x the round-trips of the first; batched, the two
    // are within a couple of calls of each other because the extra
    // chapters ride along inside the same batch.
    final small = await _restore(_backup(novels: 3, chapters: 10));
    final large = await _restore(_backup(novels: 3, chapters: 200));

    expect(small.summary.chapters, 30);
    expect(large.summary.chapters, 600);

    expect(
      large.calls,
      equals(small.calls),
      reason:
          '570 more chapters cost ${large.calls - small.calls} extra '
          'round-trips — the restore went back to writing row by row',
    );
  });

  test('a 3,000-chapter library restores in a couple of dozen calls', () async {
    // An absolute ceiling as well as a relative one: the relative test
    // above would still pass if every restore became uniformly awful.
    final result = await _restore(_backup(novels: 6, chapters: 500));

    expect(result.summary.chapters, 3000);
    expect(
      result.calls,
      lessThan(60),
      reason:
          'restoring 3,000 chapters took ${result.calls} round-trips; '
          'row-by-row this was upwards of 9,000',
    );
  });

  test('and the second restore of the same file is just as cheap', () async {
    // The merge path matters as much as the insert path — this is what
    // runs when someone restores onto a device that already has data,
    // and it takes the UPDATE branch for every chapter.
    final backup = _backup(novels: 3, chapters: 200);
    final counter = _CountingInterceptor();
    final db = AppDatabase.forTesting(
      NativeDatabase.memory().interceptWith(counter),
    );
    addTearDown(db.close);
    final service = BackupService(db);

    await service.restoreFromJson(backup);
    counter.calls = 0;
    final second = await service.restoreFromJson(backup);

    // Nothing new — it all merged into the rows already there.
    expect(second.chapters, 0);
    expect(second.novels, 0);
    expect(
      counter.calls,
      lessThan(60),
      reason:
          'the merge path took ${counter.calls} round-trips for 600 '
          'chapters',
    );
  });
}
