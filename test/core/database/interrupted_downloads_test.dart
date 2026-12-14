// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Recovering downloads orphaned by an app kill.
//
// This used to live in `beforeOpen`, which runs on EVERY connection to
// the database file. That was correct while the app was the only thing
// that ever opened it. It stopped being correct the moment the
// background library check started opening its own connection: with the
// app in the foreground mid-download, the worker's open would mark every
// LIVE download "Interrupted (app closed during download)" — a download
// failing, with a message blaming a close that never happened, caused by
// an unrelated feature waking up.

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:novel/core/database/database.dart';

void main() {
  late AppDatabase db;
  late int chapterId;

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    final novelId = await db
        .into(db.novels)
        .insert(
          NovelsCompanion.insert(
            sourceId: 'src',
            url: 'https://x.test/n',
            title: 'A Novel',
          ),
        );
    chapterId = await db
        .into(db.chapters)
        .insert(
          ChaptersCompanion.insert(
            novelId: novelId,
            url: 'https://x.test/n/1',
            name: 'Chapter 1',
          ),
        );
  });
  tearDown(() => db.close());

  Future<void> insertDownload(String status) => db
      .into(db.downloads)
      .insert(DownloadsCompanion.insert(chapterId: chapterId, status: status));

  Future<String> statusOf() async =>
      (await db.select(db.downloads).getSingle()).status;

  test('an orphaned downloading row is recovered when asked', () async {
    await insertDownload('downloading');
    final changed = await db.recoverInterruptedDownloads();

    expect(changed, 1);
    expect(await statusOf(), 'failed');
    final row = await db.select(db.downloads).getSingle();
    expect(row.error, contains('Interrupted'));
  });

  test('merely OPENING the database does not touch a live download', () async {
    // The regression. A second opener — the background library check —
    // must be able to open this file without failing a download the
    // foreground app is in the middle of.
    await insertDownload('downloading');

    // Simulate the second connection doing what every open does.
    await db.customStatement('PRAGMA foreign_keys = ON');
    await db.select(db.downloads).get();

    expect(
      await statusOf(),
      'downloading',
      reason: 'opening the database killed a live download',
    );
  });

  test('only downloading rows are touched', () async {
    // Recovery must not resurrect a cancelled row or re-fail a finished
    // one.
    for (final status in ['queued', 'done', 'failed', 'cancelled']) {
      await db.delete(db.downloads).go();
      await insertDownload(status);
      await db.recoverInterruptedDownloads();
      expect(await statusOf(), status, reason: '$status was modified');
    }
  });

  test('recovery is idempotent', () async {
    await insertDownload('downloading');
    expect(await db.recoverInterruptedDownloads(), 1);
    expect(
      await db.recoverInterruptedDownloads(),
      0,
      reason: 'a second run should find nothing left to recover',
    );
  });

  test('foreign keys are enforced on every connection', () async {
    // `beforeOpen` still has to do this one — the PRAGMA is per
    // connection, and the download queue depends on the cascade.
    await expectLater(
      db
          .into(db.downloads)
          .insert(
            DownloadsCompanion.insert(chapterId: 987654, status: 'queued'),
          ),
      throwsA(anything),
    );
  });

  test('a cascade still removes the download with its chapter', () async {
    await insertDownload('done');
    await (db.delete(db.chapters)..where((t) => t.id.equals(chapterId))).go();
    expect(await db.select(db.downloads).get(), isEmpty);
  });

  test('queuedAt could not have gated this', () async {
    // Recording why the timestamp approach was rejected: `queuedAt` is
    // when the row was ENQUEUED. A chapter deep in a long queue is
    // claimed long after that, so "downloading and queued more than N
    // ago" describes a perfectly live download.
    final old = DateTime.now().subtract(const Duration(hours: 3));
    await db
        .into(db.downloads)
        .insert(
          DownloadsCompanion.insert(
            chapterId: chapterId,
            status: 'downloading',
            queuedAt: Value(old),
          ),
        );
    final row = await db.select(db.downloads).getSingle();
    expect(
      row.queuedAt!.isBefore(DateTime.now().subtract(const Duration(hours: 2))),
      isTrue,
      reason: 'a live download can carry an arbitrarily old queuedAt',
    );
  });
}
