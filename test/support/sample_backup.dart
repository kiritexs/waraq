// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// A real backup file's bytes, for tests that restore one through the UI.
//
// Made by the app's own exporter from a small library rather than written
// by hand, so a restore test exercises the actual format — a hand-built
// fixture would keep passing after the format moved on.

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';

import 'package:novel/core/database/database.dart';
import 'package:novel/features/backup/data/backup_service.dart';

/// Novels and chapters in [sampleBackupBytes].
const int kSampleBackupNovels = 1;
const int kSampleBackupChapters = 2;

/// The source the sample novel comes from. No test database has this
/// plugin installed, so restoring the sample always reports it missing.
const String kSampleBackupSource = 'sample-source';

/// One library novel with two chapters, exported as a backup file.
Future<List<int>> sampleBackupBytes() async {
  final db = AppDatabase.forTesting(NativeDatabase.memory());
  try {
    final novelId = await db
        .into(db.novels)
        .insert(
          NovelsCompanion.insert(
            sourceId: kSampleBackupSource,
            url: '/novel/1',
            title: 'The Iron Vow',
            inLibrary: const Value(true),
          ),
        );
    for (var n = 1; n <= kSampleBackupChapters; n++) {
      await db
          .into(db.chapters)
          .insert(
            ChaptersCompanion.insert(
              novelId: novelId,
              url: '/c$n',
              name: 'Chapter $n',
              chapterNumber: Value(n.toDouble()),
            ),
          );
    }
    return await BackupService(db).exportToBytes();
  } finally {
    await db.close();
  }
}
