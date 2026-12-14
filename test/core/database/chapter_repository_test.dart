// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// upsertChapters — batch upsert preserving reading state + the guarded
// prune of vanished-but-untouched chapters. Core data-integrity logic
// shared by NovelDetailsNotifier + LibraryRefreshService.

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:novel/core/database/chapter_repository.dart';
import 'package:novel/core/database/database.dart';

void main() {
  late AppDatabase db;
  late int novelId;

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    novelId = await db
        .into(db.novels)
        .insert(
          NovelsCompanion.insert(
            sourceId: 'src',
            url: 'https://x.test/novel',
            title: 'N',
          ),
        );
  });
  tearDown(() => db.close());

  List<Map<String, dynamic>> chs(List<String> urls) => [
    for (var i = 0; i < urls.length; i++)
      {'url': urls[i], 'name': 'Ch ${i + 1}', 'chapterNumber': (i + 1)},
  ];

  Future<ChapterEntity> bySrcUrl(String url) =>
      (db.select(db.chapters)..where((t) => t.url.equals(url))).getSingle();

  Future<Set<String>> allUrls() async =>
      (await db.select(db.chapters).get()).map((r) => r.url).toSet();

  test('inserts with sourceOrder = index and dateFetch set', () async {
    await upsertChapters(db, novelId, chs(['a', 'b', 'c']));
    final rows = await (db.select(
      db.chapters,
    )..orderBy([(t) => OrderingTerm.asc(t.sourceOrder)])).get();
    expect(rows.map((r) => r.url).toList(), ['a', 'b', 'c']);
    expect(rows.map((r) => r.sourceOrder).toList(), [0, 1, 2]);
    expect(rows.every((r) => r.dateFetch != null), isTrue);
  });

  test('re-upsert updates metadata but preserves user reading state', () async {
    await upsertChapters(db, novelId, chs(['a', 'b']));
    final a = await bySrcUrl('a');
    await (db.update(db.chapters)..where((t) => t.id.equals(a.id))).write(
      const ChaptersCompanion(
        isRead: Value(true),
        isBookmarked: Value(true),
        scrollPosition: Value(0.5),
      ),
    );
    final fetchBefore = a.dateFetch;

    // Re-fetch with a renamed chapter a.
    await upsertChapters(db, novelId, [
      {'url': 'a', 'name': 'Renamed A'},
      {'url': 'b', 'name': 'Ch 2'},
    ]);

    final a2 = await bySrcUrl('a');
    expect(a2.name, 'Renamed A', reason: 'metadata IS updated');
    expect(a2.isRead, isTrue, reason: 'reading state preserved');
    expect(a2.isBookmarked, isTrue);
    expect(a2.scrollPosition, 0.5);
    expect(
      a2.dateFetch,
      fetchBefore,
      reason: 'dateFetch is insert-only — never refreshed',
    );
  });

  test('prunes a vanished untouched chapter but keeps a touched one', () async {
    await upsertChapters(db, novelId, chs(['a', 'b']));
    final a = await bySrcUrl('a');
    await (db.update(db.chapters)..where((t) => t.id.equals(a.id))).write(
      const ChaptersCompanion(isRead: Value(true)),
    );

    // New fetch: only 'c'. Both a + b vanished.
    await upsertChapters(db, novelId, chs(['c']));

    final urls = await allUrls();
    expect(urls.contains('a'), isTrue, reason: 'read → kept');
    expect(urls.contains('b'), isFalse, reason: 'untouched → pruned');
    expect(urls.contains('c'), isTrue, reason: 'newly fetched');
  });

  test('keeps a vanished bookmarked / in-progress chapter', () async {
    await upsertChapters(db, novelId, chs(['a', 'b']));
    await (db.update(db.chapters)..where((t) => t.url.equals('a'))).write(
      const ChaptersCompanion(isBookmarked: Value(true)),
    );
    await (db.update(db.chapters)..where((t) => t.url.equals('b'))).write(
      const ChaptersCompanion(scrollPosition: Value(0.3)),
    );

    await upsertChapters(db, novelId, chs(['c']));

    final urls = await allUrls();
    expect(urls.contains('a'), isTrue, reason: 'bookmarked → kept');
    expect(urls.contains('b'), isTrue, reason: 'in-progress → kept');
  });

  test('never prunes a vanished chapter that has a download row', () async {
    await upsertChapters(db, novelId, chs(['a']));
    final a = await bySrcUrl('a');
    await db
        .into(db.downloads)
        .insert(DownloadsCompanion.insert(chapterId: a.id, status: 'done'));

    // 'a' vanishes, is otherwise untouched — but has a download.
    await upsertChapters(db, novelId, chs(['b']));

    final urls = await allUrls();
    expect(
      urls.contains('a'),
      isTrue,
      reason: 'has a download → kept (else cascade orphans the file)',
    );
  });

  test('an empty fetch never prunes (transient-failure guard)', () async {
    await upsertChapters(db, novelId, chs(['a', 'b']));
    await upsertChapters(db, novelId, const []);
    expect((await allUrls()).length, 2);
  });
}
