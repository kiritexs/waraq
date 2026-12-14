// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Chapter storage layout + auto-detection.
//
// The properties that make the layout worth the refactor:
//   - chapters are written as READABLE text under human names, in reading
//     order, in a folder the user can open (the old layout wrote raw
//     plugin JSON named `<chapterId>.txt` inside app-private storage)
//   - every path is DERIVED from the chapter, and each name carries a
//     `[key]` hash of its URL — so a rescan rebuilds the download index
//     from the folder alone, which is what makes "detect chapters already
//     on disk" work after a reinstall when the old autoincrement ids are
//     gone, and what keeps a source RENAMING a novel from orphaning it
//   - `index.json` is a human-facing manifest only; losing it costs
//     nothing, which the tests below pin explicitly
//   - names are legal on Windows (the strictest filesystem we ship to)

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'package:novel/features/downloads/data/chapter_store.dart';
import 'package:novel/features/downloads/data/local_chapter_store.dart';

void main() {
  late Directory root;
  late LocalChapterStore store;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('waraq_chapters_test');
    store = LocalChapterStore(root);
  });

  tearDown(() async {
    if (await root.exists()) await root.delete(recursive: true);
  });

  ChapterRef ref({
    String sourceId = 'src',
    String novelUrl = '/novel/1',
    String novelTitle = 'The Iron Vow',
    String chapterUrl = '/c1',
    String chapterName = 'Chapter One',
    int order = 1,
  }) => ChapterRef(
    sourceId: sourceId,
    novelUrl: novelUrl,
    novelTitle: novelTitle,
    chapterUrl: chapterUrl,
    chapterName: chapterName,
    order: order,
  );

  /// The triple a scan is expected to report, in a comparable form.
  Set<String> keysOf(List<DetectedChapter> found) => {
    for (final d in found) '${d.sourceDir}|${d.novelKey}|${d.chapterKey}',
  };

  test('writes readable text under a human, order-prefixed name', () async {
    final locator = await store.writeChapter(ref(), 'First.\n\nSecond.');
    expect(locator, isNotNull);

    final file = File(locator!);
    expect(await file.exists(), isTrue);
    expect(await file.readAsString(), 'First.\n\nSecond.');
    // .../chapters/src/The Iron Vow [key]/0001 - Chapter One [key].txt
    expect(
      p.basename(file.path),
      '0001 - Chapter One [${shortKey('/c1')}].txt',
    );
    expect(
      p.basename(file.parent.path),
      'The Iron Vow [${shortKey('/novel/1')}]',
    );
    expect(p.basename(file.parent.parent.path), 'src');
    expect(p.basename(file.parent.parent.parent.path), 'chapters');
  });

  test('the path is a pure function of the chapter', () async {
    // Derivable without touching the disk: this is what lets "is it
    // downloaded?" be answered by looking, instead of by an index.
    final r = ref();
    final expected = p.join(
      root.path,
      kChaptersDirName,
      sanitizeFileName(r.sourceId),
      novelFolderName(r.novelUrl, r.novelTitle),
      chapterFileName(r.order, r.chapterName, r.chapterUrl),
    );
    expect(await store.writeChapter(r, 'body'), expected);
  });

  test('scan rebuilds the download index from the folder alone', () async {
    await store.writeChapter(ref(), 'a');
    await store.writeChapter(
      ref(chapterUrl: '/c2', chapterName: 'Two', order: 2),
      'b',
    );
    await store.writeChapter(
      ref(
        sourceId: 'other',
        novelUrl: '/n2',
        novelTitle: 'Second Novel',
        chapterUrl: '/x',
        chapterName: 'X',
      ),
      'c',
    );

    // A FRESH store over the same folder — nothing carried in memory,
    // exactly like a reinstall where the database is empty.
    final found = await LocalChapterStore(root).scan();

    expect(found, hasLength(3));
    expect(keysOf(found), {
      'src|${shortKey('/novel/1')}|${shortKey('/c1')}',
      'src|${shortKey('/novel/1')}|${shortKey('/c2')}',
      'other|${shortKey('/n2')}|${shortKey('/x')}',
    });
    for (final d in found) {
      expect(await File(d.locator).exists(), isTrue);
    }
  });

  test('scan still works with index.json deleted or corrupt', () async {
    final locator = await store.writeChapter(ref(), 'a');
    final novelDir = File(locator!).parent;

    // The whole point of dropping the index as the source of truth: a
    // user (or a half-finished write) can destroy it without costing
    // them their downloads.
    await File(p.join(novelDir.path, kChapterIndexFile)).delete();
    expect(await LocalChapterStore(root).scan(), hasLength(1));

    await File(
      p.join(novelDir.path, kChapterIndexFile),
    ).writeAsString('{ not json');
    final found = await LocalChapterStore(root).scan();
    expect(found, hasLength(1));
    expect(found.single.chapterKey, shortKey('/c1'));
  });

  test('scan reports only files that are really there', () async {
    final locator = await store.writeChapter(ref(), 'a');
    await store.writeChapter(
      ref(chapterUrl: '/c2', chapterName: 'Two', order: 2),
      'b',
    );
    // Simulate deleting one file from a file manager.
    await File(locator!).delete();

    final found = await LocalChapterStore(root).scan();
    expect(found, hasLength(1));
    expect(found.single.chapterKey, shortKey('/c2'));
  });

  test('a renamed novel or chapter is still detected', () async {
    final locator = await store.writeChapter(ref(), 'a');
    final file = File(locator!);
    final novelDir = file.parent;

    // The source retitled the series and the chapter; the readable half
    // of each name changes, the trailing key does not. Mihon keys purely
    // on names and loses the download here.
    final renamedNovelDir = Directory(
      p.join(
        novelDir.parent.path,
        'A Completely New Title [${shortKey('/novel/1')}]',
      ),
    );
    await novelDir.rename(renamedNovelDir.path);
    await File(p.join(renamedNovelDir.path, p.basename(file.path))).rename(
      p.join(renamedNovelDir.path, '0001 - Renamed [${shortKey('/c1')}].txt'),
    );

    final found = await LocalChapterStore(root).scan();
    expect(found, hasLength(1));
    expect(keysOf(found), {'src|${shortKey('/novel/1')}|${shortKey('/c1')}'});
  });

  test(
    'a file the user renamed past its key is ignored, not guessed',
    () async {
      final locator = await store.writeChapter(ref(), 'a');
      final file = File(locator!);
      await file.rename(p.join(file.parent.path, 'my notes.txt'));

      // Better to under-report than to attach the wrong chapter.
      expect(await LocalChapterStore(root).scan(), isEmpty);
    },
  );

  test('index.json maps files back to chapter URLs for a human', () async {
    await store.writeChapter(ref(), 'body');
    final locator = await store.writeChapter(
      ref(chapterUrl: '/c2', chapterName: 'Chapter Two', order: 2),
      'body2',
    );
    final index = decodeChapterIndex(
      await File(
        p.join(File(locator!).parent.path, kChapterIndexFile),
      ).readAsString(),
    )!;

    expect(index.sourceId, 'src');
    expect(index.novelUrl, '/novel/1');
    expect(index.novelTitle, 'The Iron Vow');
    expect(index.chapters, {
      '0001 - Chapter One [${shortKey('/c1')}].txt': '/c1',
      '0002 - Chapter Two [${shortKey('/c2')}].txt': '/c2',
    });
  });

  test('delete removes the file AND its index entry', () async {
    final locator = await store.writeChapter(ref(), 'a');
    await store.writeChapter(
      ref(chapterUrl: '/c2', chapterName: 'Two', order: 2),
      'b',
    );

    await store.deleteChapter(locator!);

    expect(await File(locator).exists(), isFalse);
    final index = decodeChapterIndex(
      await File(
        p.join(File(locator).parent.path, kChapterIndexFile),
      ).readAsString(),
    )!;
    expect(index.chapters.keys, ['0002 - Two [${shortKey('/c2')}].txt']);
  });

  test('read returns the text, and null once it is gone', () async {
    final locator = await store.writeChapter(ref(), 'hello');
    expect(await store.readChapter(locator!), 'hello');
    await store.deleteChapter(locator);
    expect(await store.readChapter(locator), isNull);
  });

  test('rewriting the same chapter replaces it, not duplicates it', () async {
    final a = await store.writeChapter(ref(), 'v1');
    final b = await store.writeChapter(ref(), 'v2');
    expect(a, b);
    expect(await store.readChapter(b!), 'v2');
    expect(await LocalChapterStore(root).scan(), hasLength(1));
  });

  test('two novels with the SAME title get separate folders', () async {
    final a = await store.writeChapter(ref(novelUrl: '/a'), 'x');
    final b = await store.writeChapter(ref(novelUrl: '/b'), 'y');
    expect(File(a!).parent.path, isNot(File(b!).parent.path));
    // Both still resolve back to their own novel.
    final found = await LocalChapterStore(root).scan();
    expect(found.map((d) => d.novelKey).toSet(), {
      shortKey('/a'),
      shortKey('/b'),
    });
  });

  test(
    'aux files (backups) land beside the chapters in the same root',
    () async {
      final path = await store.writeAuxFile([
        'backups',
        'waraq-backup-1.waraq',
      ], utf8.encode('zip-bytes'));
      expect(path, isNotNull);
      expect(await File(path!).readAsString(), 'zip-bytes');
      expect(p.basename(File(path).parent.path), 'backups');
      expect(await store.listAux('backups'), [path]);
    },
  );

  group('usage', () {
    test('reports zero before anything is written', () async {
      expect(await store.usageBytes(), 0);
    });

    test('sums the chapters actually on disk', () async {
      await store.writeChapter(ref(), 'a' * 100);
      await store.writeChapter(
        ref(chapterUrl: '/c2', chapterName: 'Two', order: 2),
        'b' * 200,
      );
      // Measured, not derived: >= because the per-novel manifest sits in
      // the same tree and legitimately counts toward the folder's size.
      expect(await store.usageBytes(), greaterThanOrEqualTo(300));
    });

    test('shrinks when the user deletes a chapter', () async {
      final locator = await store.writeChapter(ref(), 'x' * 5000);
      final before = await store.usageBytes();
      await store.deleteChapter(locator!);
      expect(await store.usageBytes(), lessThan(before));
    });

    test('backups are not counted as chapter storage', () async {
      // The figure answers "how much do my downloads take", so a backup
      // sitting beside them must not inflate it.
      await store.writeChapter(ref(), 'body');
      final withChaptersOnly = await store.usageBytes();
      await store.writeAuxFile(['backups', 'b.waraq'], List.filled(10000, 0));
      expect(await store.usageBytes(), withChaptersOnly);
    });
  });

  group('naming', () {
    test('is legal on Windows and keeps Arabic intact', () {
      expect(sanitizeFileName(r'a/b\c:d*e?f"g<h>i|j'), 'a b c d e f g h i j');
      expect(sanitizeFileName('CON'), '_CON');
      expect(sanitizeFileName('Chapter 1.'), 'Chapter 1');
      expect(sanitizeFileName('   '), 'untitled');
      expect(sanitizeFileName('الفصل الأول'), 'الفصل الأول');
    });

    test('chapter files sort in reading order as plain strings', () {
      final names = [
        chapterFileName(2, 'B', '/b'),
        chapterFileName(10, 'J', '/j'),
        chapterFileName(1, 'A', '/a'),
      ]..sort();
      expect(names.first, startsWith('0001'));
      expect(names.last, startsWith('0010'));
    });

    test('keys are stable, 8 hex chars, and URL-specific', () {
      expect(shortKey('/c1'), matches(RegExp(r'^[0-9a-f]{8}$')));
      expect(shortKey('/c1'), shortKey('/c1'));
      expect(shortKey('/c1'), isNot(shortKey('/c2')));
    });

    test('keyFromName reads the key back off either kind of name', () {
      expect(keyFromName('The Iron Vow [a1b2c3d4]'), 'a1b2c3d4');
      expect(keyFromName('0001 - Chapter One [a1b2c3d4].txt'), 'a1b2c3d4');
      // A title that merely ends in brackets is not a key.
      expect(keyFromName('Some Novel [Complete]'), isNull);
      expect(keyFromName('plain name.txt'), isNull);
    });

    test('a title full of illegal characters still yields a usable name', () {
      // Sanitizing can flatten a title to nothing; the key keeps the
      // folder unique and detectable anyway.
      final name = novelFolderName('/n', r'///');
      expect(name, 'untitled [${shortKey('/n')}]');
      expect(keyFromName(name), shortKey('/n'));
    });
  });
}
