// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// How a source stops being marked "not responding".
//
// The flag had exactly one writer — the library sweep — and nothing
// else ever cleared it. So a source could be opened, browsed, searched
// and read from all day while still wearing the badge, and a source
// with no library novels is never swept at all, which made the badge
// permanent with no action available to remove it.
//
// It also travelled in backups. It is a VERDICT about one device's last
// sweep, not a preference, so restoring one imported a judgement that
// could be weeks old about a different network.

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:novel/core/database/database.dart';
import 'package:novel/core/settings/app_settings_service.dart';
import 'package:novel/core/utils/source_health.dart';
import 'package:novel/features/backup/data/backup_service.dart';

void main() {
  late AppDatabase db;
  late AppSettingsService settings;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    settings = AppSettingsService(db);
  });
  tearDown(() => db.close());

  group('the backup boundary', () {
    test('source health is device-local and does not travel', () {
      expect(
        kDeviceLocalSettingKeys,
        contains('sources_failing'),
        reason: 'a stale "not responding" verdict rode into a fresh install',
      );
    });

    test('an exported backup omits it', () async {
      await settings.setFailingSources({'dead-src': DateTime(2026)});
      await settings.set('reader_font_size', '18');

      final json = await BackupService(db).buildBackupJson();
      final exported = (json['settings'] as Map).keys.toSet();

      expect(exported, contains('reader_font_size'));
      expect(
        exported,
        isNot(contains('sources_failing')),
        reason: 'the verdict was exported with the preferences',
      );
    });

    test('a backup that already carries one does not import it', () async {
      // Backups made before this fix still have the key in them.
      await BackupService(db).restoreFromJson({
        'version': 1,
        'novels': <dynamic>[],
        'settings': {'sources_failing': '{"dead-src":"2026-01-01T00:00:00.0"}'},
      });
      expect(
        await settings.getFailingSources(),
        isEmpty,
        reason: 'an old backup re-imported the stale verdict',
      );
    });
  });

  group('the rule itself', () {
    test('a source that answered for one novel is not dead', () {
      // Already true, and re-pinned here because the recovery path
      // above must not be the ONLY thing keeping a working source
      // unbadged.
      final next = resolveSourceHealth(
        current: {'s': DateTime(2026)},
        okBySource: {'s': 1},
        failBySource: {'s': 4},
        now: DateTime(2026, 2),
      );
      expect(next, isEmpty);
    });

    test('a source the sweep never touched keeps its flag', () {
      final flagged = {'s': DateTime(2026)};
      expect(
        resolveSourceHealth(
          current: flagged,
          okBySource: const {},
          failBySource: const {},
          now: DateTime(2026, 2),
        ),
        flagged,
        reason: 'a filtered refresh looked like a recovery',
      );
    });
  });

  group('clearing it', () {
    test('removing one source leaves the others flagged', () async {
      // The shape of what a successful plugin call does.
      await settings.setFailingSources({
        'alive': DateTime(2026),
        'dead': DateTime(2026),
      });
      final failing = await settings.getFailingSources();
      await settings.setFailingSources(
        Map<String, DateTime>.from(failing)..remove('alive'),
      );

      final after = await settings.getFailingSources();
      expect(after.keys, ['dead']);
    });

    test('the stored map survives a round trip', () async {
      final when = DateTime(2026, 3, 4, 5, 6);
      await settings.setFailingSources({'s': when});
      expect((await settings.getFailingSources())['s'], when);
    });
  });

  group('a novel that is merely gone', () {
    test('one dead novel on a working source does not flag it', () async {
      // The conservative half of the rule, which is what stops the
      // badge appearing over a source that simply lost one title.
      await db
          .into(db.novels)
          .insert(
            NovelsCompanion.insert(
              sourceId: 's',
              url: 'https://x.test/gone',
              title: 'Gone',
              inLibrary: const Value(true),
            ),
          );
      final next = resolveSourceHealth(
        current: const {},
        okBySource: {'s': 9},
        failBySource: {'s': 1},
        now: DateTime(2026),
      );
      expect(next, isEmpty);
    });
  });
}
