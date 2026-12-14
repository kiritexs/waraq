// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// The Android download backend, against an in-memory SAF tree.
//
// SafChapterStore is the ONLY place Android downloads are written, and it
// had no tests. Each contract below has shipped a bug before:
//
//   * temp-then-rename — a chapter killed mid-write sat under its final,
//     keyed name, and the next reindex adopted it as a finished download
//     that stops halfway;
//   * delete-then-rename — SAF's rename invents `(1)` rather than replace,
//     so re-downloading piled up copies the app could no longer see;
//   * `overwrite: true` — the same SAF trap on plain writes, which made a
//     second `index.json` per novel folder;
//   * scan must THROW when the folder is unreachable — the reindex reads
//     an empty scan as "every download is gone" and prunes them all.

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:novel/features/downloads/data/chapter_store.dart';
import 'package:novel/features/downloads/data/saf_chapter_store.dart';

import '../../support/fake_saf.dart';

void main() {
  late FakeSaf saf;
  late SafChapterStore store;

  setUp(() {
    saf = FakeSaf();
    store = SafChapterStore(
      treeUri: FakeSaf.rootUri,
      util: saf.util,
      stream: saf.stream,
    );
  });

  ChapterRef ref({String url = 'https://s.test/c1', int order = 1}) =>
      ChapterRef(
        sourceId: 'src',
        novelUrl: 'https://s.test/novel',
        novelTitle: 'Novel',
        chapterUrl: url,
        chapterName: 'Chapter $order',
        order: order,
      );

  List<String> novelDir() => saf.namesIn([
    kChaptersDirName,
    sanitizeFileName('src'),
    novelFolderName('https://s.test/novel', 'Novel'),
  ]);

  test('a chapter is written, read back, and found by a scan', () async {
    final locator = await store.writeChapter(ref(), 'Once upon a time');

    expect(locator, isNotNull);
    expect(await store.readChapter(locator!), 'Once upon a time');
    final found = await store.scan();
    expect(found, hasLength(1));
    expect(found.single.locator, locator);
  });

  test('only the finished file and the index are left behind', () async {
    await store.writeChapter(ref(), 'text');

    expect(
      novelDir(),
      [chapterFileName(1, 'Chapter 1', 'https://s.test/c1'), kChapterIndexFile]
        ..sort(),
    );
  });

  test(
    'a write killed before the rename leaves nothing a scan adopts',
    () async {
      // The truncated file must not sit under the final, keyed name, or the
      // next reindex marks it a finished download.
      saf.failNextRename = true;

      expect(await store.writeChapter(ref(), 'half a chap'), isNull);

      expect(await store.scan(), isEmpty);
      expect(
        novelDir().where((n) => n.endsWith('.txt')),
        isEmpty,
        reason: 'only `.part` litter may remain',
      );
    },
  );

  test(
    're-downloading replaces the chapter instead of piling up copies',
    () async {
      await store.writeChapter(ref(), 'first');
      final locator = await store.writeChapter(ref(), 'second');

      final txt = novelDir().where((n) => n.endsWith('.txt')).toList();
      expect(txt, hasLength(1), reason: 'SAF invented a "(1)" copy: $txt');
      expect(await store.readChapter(locator!), 'second');
      expect(await store.scan(), hasLength(1));
    },
  );

  test('the novel index is rewritten, never duplicated', () async {
    await store.writeChapter(ref(url: 'https://s.test/c1', order: 1), 'a');
    await store.writeChapter(ref(url: 'https://s.test/c2', order: 2), 'b');

    expect(novelDir().where((n) => n.startsWith('index')), [kChapterIndexFile]);
    final found = await store.scan();
    final index = decodeChapterIndex(
      (await store.readNovelIndex(found.first.novelDirLocator))!,
    );
    expect(
      index!.chapters.values,
      containsAll(['https://s.test/c1', 'https://s.test/c2']),
    );
  });

  test('a folder whose grant was revoked makes scan THROW', () async {
    await store.writeChapter(ref(), 'text');
    saf.revoked = true;

    // Not an empty list: that would read as "every download was deleted".
    await expectLater(store.scan(), throwsA(isA<ChapterStoreUnavailable>()));
  });

  test('a reachable folder with nothing downloaded yet scans empty', () async {
    expect(await store.scan(), isEmpty);
  });

  test('an aux file written again under its name replaces it', () async {
    await store.writeAuxFile(['backups', 'latest.waraq'], utf8.encode('old'));
    await store.writeAuxFile(['backups', 'latest.waraq'], utf8.encode('new'));

    expect(saf.namesIn(['backups']), ['latest.waraq']);
    expect(
      utf8.decode((await store.readAuxFile(['backups', 'latest.waraq']))!),
      'new',
    );
  });

  test('deleting a chapter removes its file', () async {
    final locator = await store.writeChapter(ref(), 'text');

    await store.deleteChapter(locator!);

    expect(await store.scan(), isEmpty);
    expect(await store.readChapter(locator), isNull);
  });

  test(
    'with no folder chosen, writes do nothing and scans are empty',
    () async {
      final none = SafChapterStore(
        treeUri: null,
        util: saf.util,
        stream: saf.stream,
      );

      expect(none.isReady, isFalse);
      expect(await none.writeChapter(ref(), 'text'), isNull);
      expect(await none.scan(), isEmpty);
    },
  );
}
