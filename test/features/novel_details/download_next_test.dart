// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// The "download next N unread chapters" eligibility rule
// (`nextDownloadableChapterIds`). Pure logic over an in-memory DB's
// ChapterEntity rows + a captured download-status map, so the contract —
// unread AND not downloaded/queued/downloading, in reading order — is
// pinned independent of the widget that calls it.

import 'package:drift/drift.dart' show OrderingTerm, Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:novel/core/database/database.dart';
import 'package:novel/features/downloads/data/download_service.dart';
import 'package:novel/features/novel_details/ui/novel_details_screen.dart';

void main() {
  late AppDatabase db;

  setUp(() => db = AppDatabase.forTesting(NativeDatabase.memory()));
  tearDown(() => db.close());

  Future<int> addChapter({
    required int novelId,
    required String url,
    required String name,
    bool isRead = false,
  }) {
    return db
        .into(db.chapters)
        .insert(
          ChaptersCompanion.insert(
            novelId: novelId,
            url: url,
            name: name,
            isRead: Value(isRead),
          ),
        );
  }

  Future<List<ChapterEntity>> readingOrder(int novelId) =>
      (db.select(db.chapters)..orderBy([(t) => OrderingTerm.asc(t.id)])).get();

  test(
    'picks unread & not downloaded/queued/downloading, keeps order',
    () async {
      final novelId = await db
          .into(db.novels)
          .insert(NovelsCompanion.insert(sourceId: 's', url: 'u', title: 't'));
      await addChapter(
        novelId: novelId,
        url: '/1',
        name: 'C1',
        isRead: true,
      ); // read → excluded
      final c2 = await addChapter(novelId: novelId, url: '/2', name: 'C2');
      final c3 = await addChapter(novelId: novelId, url: '/3', name: 'C3');
      final c4 = await addChapter(novelId: novelId, url: '/4', name: 'C4');
      final c5 = await addChapter(novelId: novelId, url: '/5', name: 'C5');
      final c6 = await addChapter(novelId: novelId, url: '/6', name: 'C6');

      final statuses = <int, DownloadStatus>{
        c3: DownloadStatus.done, // excluded
        c4: DownloadStatus.queued, // excluded
        c5: DownloadStatus.downloading, // excluded
        // a `failed` row IS re-downloadable, so leave c6 as failed:
        c6: DownloadStatus.failed,
      };

      final ids = nextDownloadableChapterIds(
        await readingOrder(novelId),
        statuses,
      );
      // c1 read, c3 done, c4 queued, c5 downloading dropped; c2 (no row) and
      // c6 (failed) kept, in reading order.
      expect(ids, [c2, c6]);
      // The caller takes the first N.
      expect(ids.take(1).toList(), [c2]);
    },
  );

  test('empty when every chapter is read / done / in-flight', () async {
    final novelId = await db
        .into(db.novels)
        .insert(NovelsCompanion.insert(sourceId: 's', url: 'u', title: 't'));
    await addChapter(novelId: novelId, url: '/a', name: 'A', isRead: true);
    final b = await addChapter(novelId: novelId, url: '/b', name: 'B');
    final c = await addChapter(novelId: novelId, url: '/c', name: 'C');

    final statuses = <int, DownloadStatus>{
      b: DownloadStatus.done,
      c: DownloadStatus.downloading,
    };
    expect(
      nextDownloadableChapterIds(await readingOrder(novelId), statuses),
      isEmpty,
    );
  });
}
