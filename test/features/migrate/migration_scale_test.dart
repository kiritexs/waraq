// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Migrating a long novel must not cost a database round trip per chapter.
//
// The database runs on a background isolate, so every awaited statement
// is a message there and back. Migration used to issue about four per
// chapter — copy the reading state, repoint the history, look for a
// download on the target, move the download — so a 3,000-chapter novel
// took roughly 12,000 round trips. Counted here through a drift
// interceptor, which sees inside the migration's transaction too.

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:novel/core/database/database.dart';
import 'package:novel/core/plugins/plugin_service.dart';
import 'package:novel/features/migrate/data/migration_service.dart';

class _Counter extends QueryInterceptor {
  int statements = 0;

  @override
  Future<void> runBatched(QueryExecutor e, BatchedStatements s) {
    statements++;
    return super.runBatched(e, s);
  }

  @override
  Future<void> runCustom(QueryExecutor e, String s, List<Object?> a) {
    statements++;
    return super.runCustom(e, s, a);
  }

  @override
  Future<int> runInsert(QueryExecutor e, String s, List<Object?> a) {
    statements++;
    return super.runInsert(e, s, a);
  }

  @override
  Future<int> runDelete(QueryExecutor e, String s, List<Object?> a) {
    statements++;
    return super.runDelete(e, s, a);
  }

  @override
  Future<int> runUpdate(QueryExecutor e, String s, List<Object?> a) {
    statements++;
    return super.runUpdate(e, s, a);
  }

  @override
  Future<List<Map<String, Object?>>> runSelect(
    QueryExecutor e,
    String s,
    List<Object?> a,
  ) {
    statements++;
    return super.runSelect(e, s, a);
  }
}

class _Plugins implements PluginService {
  _Plugins(this.details);

  final Map<String, dynamic> details;

  @override
  Future<Map<String, dynamic>> getNovelDetails(String p, String u) async =>
      details;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  const chapterCount = 300;

  test('a $chapterCount-chapter novel migrates in a handful of statements, '
      'with everything carried over', () async {
    final counter = _Counter();
    final db = AppDatabase.forTesting(
      NativeDatabase.memory().interceptWith(counter),
    );
    addTearDown(db.close);

    final novelId = await db
        .into(db.novels)
        .insert(
          NovelsCompanion.insert(
            sourceId: 'src',
            url: '/src/novel',
            title: 'Long Novel',
            inLibrary: const Value(true),
          ),
        );
    final oldIds = <int>[];
    for (var i = 1; i <= chapterCount; i++) {
      oldIds.add(
        await db
            .into(db.chapters)
            .insert(
              ChaptersCompanion.insert(
                novelId: novelId,
                url: '/src/c$i',
                name: 'Chapter $i',
                chapterNumber: Value(i.toDouble()),
                isRead: Value(i.isEven),
              ),
            ),
      );
    }
    await db.batch((b) {
      for (final id in oldIds) {
        b.insert(
          db.historyEntries,
          HistoryEntriesCompanion.insert(chapterId: id, readAt: DateTime(2024)),
        );
        if (id.isOdd) {
          b.insert(
            db.downloads,
            DownloadsCompanion.insert(
              chapterId: id,
              status: 'done',
              localPath: Value('/files/$id.txt'),
            ),
          );
        }
      }
    });
    final source = await (db.select(
      db.novels,
    )..where((t) => t.id.equals(novelId))).getSingle();

    final service = MigrationService(
      db,
      _Plugins({
        'title': 'Long Novel',
        'chapters': [
          for (var i = 1; i <= chapterCount; i++)
            {'url': '/tgt/c$i', 'name': 'Chapter $i', 'chapterNumber': i},
        ],
      }),
    );

    counter.statements = 0;
    final outcome = await service.migrate(
      source: source,
      targetPluginId: 'tgt',
      targetUrl: '/tgt/novel',
      targetTitle: 'Long Novel',
    );
    final spent = counter.statements;

    expect(outcome.success, isTrue, reason: outcome.error);
    expect(
      spent,
      lessThan(40),
      reason: 'about four statements per chapter is the bug: $spent',
    );

    // And the batching lost nothing.
    final newId = outcome.newNovelId!;
    final newChapters = await (db.select(
      db.chapters,
    )..where((t) => t.novelId.equals(newId))).get();
    final newIds = {for (final c in newChapters) c.id};
    expect(newChapters.where((c) => c.isRead), hasLength(chapterCount ~/ 2));
    final history = await db.select(db.historyEntries).get();
    expect(history, hasLength(chapterCount));
    expect(history.every((h) => newIds.contains(h.chapterId)), isTrue);
    final downloads = await db.select(db.downloads).get();
    expect(downloads, hasLength(chapterCount ~/ 2));
    expect(downloads.every((d) => newIds.contains(d.chapterId)), isTrue);
  });
}
