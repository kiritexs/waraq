// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Restoring a backup that is not perfect.
//
// A backup file is the user's only copy of a library they may have spent
// years building, and it arrives from a filesystem, a cloud sync, or
// another device — so "slightly wrong" is a normal state, not an
// exceptional one. The two failure modes that matter are both quiet:
//
//   One malformed row aborting the whole restore loses everything else
//   in the file.
//
//   A file that is not a backup at all "restoring" zero of everything
//   reads as success, and leaves the user unsure whether their library
//   was just replaced with nothing.

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:novel/core/database/database.dart';
import 'package:novel/features/backup/data/backup_service.dart';

void main() {
  late AppDatabase db;
  late BackupService service;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    service = BackupService(db);
  });
  tearDown(() => db.close());

  Map<String, dynamic> backup({
    List<dynamic>? novels,
    List<dynamic>? categories,
  }) => {
    'formatVersion': kBackupFormatVersion,
    'novels': novels ?? const [],
    'categories': categories ?? const [],
  };

  test('a file with none of our keys is refused, not "restored"', () async {
    await expectLater(
      service.restoreFromJson({'something': 'else', 'count': 3}),
      throwsA(isA<BackupFormatException>()),
    );
  });

  test('a newer format version is refused with a readable reason', () async {
    await expectLater(
      service.restoreFromJson({'formatVersion': kBackupFormatVersion + 5}),
      throwsA(
        isA<BackupFormatException>().having(
          (e) => e.toString(),
          'message',
          contains('newer version'),
        ),
      ),
    );
  });

  test('one malformed novel does not cost the user the others', () async {
    final summary = await service.restoreFromJson(
      backup(
        novels: [
          {
            'sourceId': 'src',
            'url': 'https://x.test/a',
            'title': 'Good One',
            'inLibrary': true,
          },
          'this is not an object at all',
          {
            'sourceId': 'src',
            'url': 'https://x.test/b',
            'title': 'Also Good',
            'inLibrary': true,
          },
        ],
      ),
    );

    final titles = (await db.select(db.novels).get()).map((n) => n.title);
    expect(
      titles,
      containsAll(['Good One', 'Also Good']),
      reason: 'a junk entry took the valid ones down with it',
    );
    expect(summary.novels, 2);
  });

  test('a malformed category is skipped the same way', () async {
    await service.restoreFromJson(
      backup(
        categories: [
          {'name': 'Reading'},
          42,
          {'name': 'Finished'},
        ],
      ),
    );
    final names = (await db.select(db.categories).get()).map((c) => c.name);
    expect(names, containsAll(['Reading', 'Finished']));
  });

  test(
    'a novel missing its required fields is skipped, not inserted',
    () async {
      await service.restoreFromJson(
        backup(
          novels: [
            {'title': 'No url or source'},
            {
              'sourceId': 'src',
              'url': 'https://x.test/ok',
              'title': 'Fine',
              'inLibrary': true,
            },
          ],
        ),
      );
      final rows = await db.select(db.novels).get();
      expect(rows, hasLength(1));
      expect(rows.single.title, 'Fine');
    },
  );

  test(
    'an empty but well-formed backup restores nothing and says so',
    () async {
      // Distinct from the not-a-backup case: this IS one, it just has no
      // content, and reporting zero is the honest answer.
      final summary = await service.restoreFromJson(backup());
      expect(summary.novels, 0);
      expect(await db.select(db.novels).get(), isEmpty);
    },
  );

  test('restoring twice does not duplicate the library', () async {
    // Cloud sync hands people the same file twice more often than not.
    final data = backup(
      novels: [
        {
          'sourceId': 'src',
          'url': 'https://x.test/a',
          'title': 'Once',
          'inLibrary': true,
        },
      ],
    );
    await service.restoreFromJson(data);
    await service.restoreFromJson(data);
    expect(await db.select(db.novels).get(), hasLength(1));
  });
}
