// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// MigrationService tests — the transactional core of Migrate.
//
// Runs against an in-memory Drift DB with a fake PluginService, so the
// whole re-key path (chapter matching, reading-state transfer, history +
// download move, category relink, old-row retirement) is exercised with
// no isolate / network.

import 'package:drift/drift.dart' show OrderingTerm, Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:novel/core/database/database.dart';
import 'package:novel/core/plugins/plugin_service.dart';
import 'package:novel/features/migrate/data/migration_service.dart';

/// Minimal PluginService stand-in — migrate() only ever calls
/// getNovelDetails. Everything else routes through noSuchMethod (and
/// throws if unexpectedly hit).
class _FakePluginService implements PluginService {
  _FakePluginService(this.details);

  final Map<String, dynamic> details;

  @override
  Future<Map<String, dynamic>> getNovelDetails(
    String pluginId,
    String novelUrl,
  ) async => details;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late AppDatabase db;

  setUp(() => db = AppDatabase.forTesting(NativeDatabase.memory()));
  tearDown(() => db.close());

  /// Inserts a library novel on `src` with three chapters carrying
  /// reading state, plus a history row, a download row, and a category
  /// link. Returns the source novel + its chapter ids (ch1..ch3).
  Future<({NovelEntity novel, int ch1, int ch2, int ch3, int catId})>
  seedSource() async {
    final novelId = await db
        .into(db.novels)
        .insert(
          NovelsCompanion.insert(
            sourceId: 'src',
            url: '/src/novel',
            title: 'Test Novel',
            language: const Value('en'),
            inLibrary: const Value(true),
            dateAdded: Value(DateTime(2020, 1, 1)),
            dateAddedToLibrary: Value(DateTime(2020, 1, 2)),
          ),
        );

    final ch1 = await db
        .into(db.chapters)
        .insert(
          ChaptersCompanion.insert(
            novelId: novelId,
            url: '/src/c1',
            name: 'Chapter 1',
            chapterNumber: const Value(1),
            isRead: const Value(true),
            scrollPosition: const Value(0.5),
            lastReadAt: Value(DateTime(2021, 6, 1)),
          ),
        );
    final ch2 = await db
        .into(db.chapters)
        .insert(
          ChaptersCompanion.insert(
            novelId: novelId,
            url: '/src/c2',
            name: 'Chapter 2',
            chapterNumber: const Value(2),
            isBookmarked: const Value(true),
          ),
        );
    final ch3 = await db
        .into(db.chapters)
        .insert(
          ChaptersCompanion.insert(
            novelId: novelId,
            url: '/src/c3',
            name: 'Chapter 3',
            chapterNumber: const Value(3),
            isRead: const Value(true),
          ),
        );

    await db
        .into(db.historyEntries)
        .insert(
          HistoryEntriesCompanion.insert(
            chapterId: ch1,
            readAt: DateTime(2021, 6, 1),
          ),
        );
    await db
        .into(db.downloads)
        .insert(
          DownloadsCompanion.insert(
            chapterId: ch2,
            status: 'done',
            localPath: const Value('/files/ch2.txt'),
          ),
        );
    final catId = await db
        .into(db.categories)
        .insert(CategoriesCompanion.insert(name: 'Reading'));
    await db
        .into(db.novelCategories)
        .insert(
          NovelCategoriesCompanion.insert(novelId: novelId, categoryId: catId),
        );

    // Point "last read" at ch1 so the resume-pointer remap is exercised.
    await (db.update(db.novels)..where((t) => t.id.equals(novelId))).write(
      NovelsCompanion(lastReadChapterId: Value(ch1)),
    );

    final novel = await (db.select(
      db.novels,
    )..where((t) => t.id.equals(novelId))).getSingle();
    return (novel: novel, ch1: ch1, ch2: ch2, ch3: ch3, catId: catId);
  }

  Map<String, dynamic> targetDetails(List<Map<String, dynamic>> chapters) => {
    'title': 'Test Novel (Target)',
    'author': 'Someone',
    'chapters': chapters,
  };

  test(
    'happy path: full state transfers and old row leaves the library',
    () async {
      final seed = await seedSource();
      final service = MigrationService(
        db,
        _FakePluginService(
          targetDetails([
            {'url': '/tgt/c1', 'name': 'Chapter 1', 'chapterNumber': 1},
            {'url': '/tgt/c2', 'name': 'Chapter 2', 'chapterNumber': 2},
            {'url': '/tgt/c3', 'name': 'Chapter 3', 'chapterNumber': 3},
          ]),
        ),
      );

      final outcome = await service.migrate(
        source: seed.novel,
        targetPluginId: 'tgt',
        targetUrl: '/tgt/novel',
        targetTitle: 'Test Novel',
      );

      expect(outcome.success, isTrue);
      final newId = outcome.newNovelId!;
      expect(newId, isNot(seed.novel.id));

      // New novel row — target source, in library, "added" dates preserved.
      final newNovel = await (db.select(
        db.novels,
      )..where((t) => t.id.equals(newId))).getSingle();
      expect(newNovel.sourceId, 'tgt');
      expect(newNovel.url, '/tgt/novel');
      expect(newNovel.inLibrary, isTrue);
      expect(newNovel.dateAdded, DateTime(2020, 1, 1));
      expect(newNovel.dateAddedToLibrary, DateTime(2020, 1, 2));

      // Old novel retired but retained.
      final oldNovel = await (db.select(
        db.novels,
      )..where((t) => t.id.equals(seed.novel.id))).getSingle();
      expect(oldNovel.inLibrary, isFalse);

      // Reading state landed on the matched target chapters.
      final newChapters =
          await (db.select(db.chapters)
                ..where((t) => t.novelId.equals(newId))
                ..orderBy([(t) => OrderingTerm.asc(t.chapterNumber)]))
              .get();
      expect(newChapters, hasLength(3));
      final nc1 = newChapters[0], nc2 = newChapters[1];
      expect(nc1.isRead, isTrue);
      expect(nc1.scrollPosition, 0.5);
      expect(nc1.lastReadAt, DateTime(2021, 6, 1));
      expect(nc2.isBookmarked, isTrue);

      // Resume pointer remapped to the new chapter id.
      expect(newNovel.lastReadChapterId, nc1.id);

      // History moved to the new chapter.
      final history = await db.select(db.historyEntries).get();
      expect(history, hasLength(1));
      expect(history.single.chapterId, nc1.id);

      // Download moved to the new chapter (file path unchanged).
      final downloads = await db.select(db.downloads).get();
      expect(downloads, hasLength(1));
      expect(downloads.single.chapterId, nc2.id);
      expect(downloads.single.localPath, '/files/ch2.txt');

      // Category relinked to the new novel; old link gone.
      final links = await db.select(db.novelCategories).get();
      expect(links, hasLength(1));
      expect(links.single.novelId, newId);
      expect(links.single.categoryId, seed.catId);
    },
  );

  test(
    'unmatched source chapter keeps its state on the retained old row',
    () async {
      final seed = await seedSource();
      // Target lacks Chapter 3.
      final service = MigrationService(
        db,
        _FakePluginService(
          targetDetails([
            {'url': '/tgt/c1', 'name': 'Chapter 1', 'chapterNumber': 1},
            {'url': '/tgt/c2', 'name': 'Chapter 2', 'chapterNumber': 2},
          ]),
        ),
      );

      final outcome = await service.migrate(
        source: seed.novel,
        targetPluginId: 'tgt',
        targetUrl: '/tgt/novel',
        targetTitle: 'Test Novel',
      );
      expect(outcome.success, isTrue);

      final newChapters = await (db.select(
        db.chapters,
      )..where((t) => t.novelId.equals(outcome.newNovelId!))).get();
      expect(newChapters, hasLength(2));

      // The old (now-unlibraried) novel still owns all three chapters — the
      // read Chapter 3 didn't vanish.
      final oldChapters = await (db.select(
        db.chapters,
      )..where((t) => t.novelId.equals(seed.novel.id))).get();
      expect(oldChapters, hasLength(3));
    },
  );

  test(
    'same source, new address: the site moved, the progress moves too',
    () async {
      // The phone report: Novel Paradise moved to /np-light/, the old
      // addresses died, and the library's novels could not update or load.
      // Mihon's answer is a migration to the SAME source.
      final seed = await seedSource();
      final service = MigrationService(
        db,
        _FakePluginService(
          targetDetails([
            {
              'url': '/src/np-light/c1',
              'name': 'Chapter 1',
              'chapterNumber': 1,
            },
            {
              'url': '/src/np-light/c2',
              'name': 'Chapter 2',
              'chapterNumber': 2,
            },
            {
              'url': '/src/np-light/c3',
              'name': 'Chapter 3',
              'chapterNumber': 3,
            },
          ]),
        ),
      );

      final outcome = await service.migrate(
        source: seed.novel,
        targetPluginId: 'src',
        targetUrl: '/src/np-light/novel',
        targetTitle: 'Test Novel',
      );

      expect(outcome.success, isTrue);
      final newId = outcome.newNovelId!;
      expect(newId, isNot(seed.novel.id));
      final rows = await (db.select(
        db.novels,
      )..orderBy([(t) => OrderingTerm.asc(t.id)])).get();
      expect(rows.map((n) => (n.sourceId, n.url, n.inLibrary)), [
        ('src', '/src/novel', false),
        ('src', '/src/np-light/novel', true),
      ]);
      final chapters =
          await (db.select(db.chapters)
                ..where((t) => t.novelId.equals(newId))
                ..orderBy([(t) => OrderingTerm.asc(t.chapterNumber)]))
              .get();
      expect(chapters.map((c) => (c.isRead, c.isBookmarked)), [
        (true, false),
        (false, true),
        (true, false),
      ]);
      final links = await db.select(db.novelCategories).get();
      expect(links.single.novelId, newId);
    },
  );

  test(
    'copy: the target gets the state, the original keeps all of its own',
    () async {
      // "Copy the history" when adding a same-named novel: both stay.
      final seed = await seedSource();
      final service = MigrationService(
        db,
        _FakePluginService(
          targetDetails([
            {'url': '/tgt/c1', 'name': 'Chapter 1', 'chapterNumber': 1},
            {'url': '/tgt/c2', 'name': 'Chapter 2', 'chapterNumber': 2},
            {'url': '/tgt/c3', 'name': 'Chapter 3', 'chapterNumber': 3},
          ]),
        ),
      );

      final outcome = await service.migrate(
        source: seed.novel,
        targetPluginId: 'tgt',
        targetUrl: '/tgt/novel',
        targetTitle: 'Test Novel',
        keepSource: true,
      );
      expect(outcome.success, isTrue);
      final newId = outcome.newNovelId!;

      Future<NovelEntity> novelRow(int id) =>
          (db.select(db.novels)..where((t) => t.id.equals(id))).getSingle();
      // Both in the library.
      expect((await novelRow(seed.novel.id)).inLibrary, isTrue);
      expect((await novelRow(newId)).inLibrary, isTrue);

      // Reading state copied; the original's untouched.
      final newChapters =
          await (db.select(db.chapters)
                ..where((t) => t.novelId.equals(newId))
                ..orderBy([(t) => OrderingTerm.asc(t.chapterNumber)]))
              .get();
      expect(newChapters[0].isRead, isTrue);
      expect(newChapters[1].isBookmarked, isTrue);
      final oldCh1 = await (db.select(
        db.chapters,
      )..where((t) => t.id.equals(seed.ch1))).getSingle();
      expect(oldCh1.isRead, isTrue);

      // History copied, not moved: one entry on each chapter 1.
      final history = await db.select(db.historyEntries).get();
      expect(history.map((h) => h.chapterId).toSet(), {
        seed.ch1,
        newChapters[0].id,
      });

      // The download stays with the novel that has the file.
      final downloads = await db.select(db.downloads).get();
      expect(downloads.single.chapterId, seed.ch2);

      // The category is on both.
      final links = await db.select(db.novelCategories).get();
      expect(links.map((l) => l.novelId).toSet(), {seed.novel.id, newId});
    },
  );

  test('fetch failure yields a failed outcome and touches nothing', () async {
    final seed = await seedSource();
    // Fake that throws on getNovelDetails.
    final service = MigrationService(db, _ThrowingPluginService());

    final outcome = await service.migrate(
      source: seed.novel,
      targetPluginId: 'tgt',
      targetUrl: '/tgt/novel',
      targetTitle: 'Test Novel',
    );

    expect(outcome.success, isFalse);
    expect(outcome.error, isNotNull);

    // Source novel untouched — still in library.
    final oldNovel = await (db.select(
      db.novels,
    )..where((t) => t.id.equals(seed.novel.id))).getSingle();
    expect(oldNovel.inLibrary, isTrue);
    // No target novel created.
    final tgtNovels = await (db.select(
      db.novels,
    )..where((t) => t.sourceId.equals('tgt'))).get();
    expect(tgtNovels, isEmpty);
  });

  test(
    'injective matching: two old chapters near one target do not clobber',
    () async {
      final novelId = await db
          .into(db.novels)
          .insert(
            NovelsCompanion.insert(
              sourceId: 'src',
              url: '/n',
              title: 'T',
              inLibrary: const Value(true),
            ),
          );
      // Old "Ch 7" (read) and "Ch 7.4" (bookmarked) — both within ±0.5 of the
      // target's single "Ch 7".
      await db
          .into(db.chapters)
          .insert(
            ChaptersCompanion.insert(
              novelId: novelId,
              url: '/c7',
              name: 'Ch 7',
              chapterNumber: const Value(7),
              isRead: const Value(true),
            ),
          );
      await db
          .into(db.chapters)
          .insert(
            ChaptersCompanion.insert(
              novelId: novelId,
              url: '/c74',
              name: 'Ch 7.4',
              chapterNumber: const Value(7.4),
              isBookmarked: const Value(true),
            ),
          );
      final source = await (db.select(
        db.novels,
      )..where((t) => t.id.equals(novelId))).getSingle();

      final service = MigrationService(
        db,
        _FakePluginService(
          targetDetails([
            {'url': '/t7', 'name': 'Ch 7', 'chapterNumber': 7},
          ]),
        ),
      );
      final outcome = await service.migrate(
        source: source,
        targetPluginId: 'tgt',
        targetUrl: '/t',
        targetTitle: 'T',
      );
      expect(outcome.success, isTrue);

      final newCh = await (db.select(
        db.chapters,
      )..where((t) => t.novelId.equals(outcome.newNovelId!))).get();
      expect(newCh, hasLength(1));
      // The exact match (old "Ch 7") claimed the target — its read state
      // transferred and the 7.4 bookmark did NOT clobber it.
      expect(newCh.single.isRead, isTrue);
      expect(newCh.single.isBookmarked, isFalse);
    },
  );
}

class _ThrowingPluginService implements PluginService {
  @override
  Future<Map<String, dynamic>> getNovelDetails(
    String pluginId,
    String novelUrl,
  ) async => throw Exception('network down');

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
