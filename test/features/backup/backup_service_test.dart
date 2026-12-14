// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Backup / restore round-trip + merge semantics.
//
// This is data-loss-adjacent code, so the properties pinned here are the
// ones that would hurt if they broke:
//   - a full round-trip preserves library + reading state + history
//   - restore keys on NATURAL identity, so it works on a device where the
//     autoincrement ids differ
//   - merging is ADDITIVE and OR-merges read state — restoring an OLD
//     backup can never un-read a chapter you have since finished
//   - live session cookies and plugin jsCode are never written to a backup
//   - a newer format version is refused rather than silently half-applied

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:novel/core/database/database.dart';
import 'package:novel/features/backup/data/backup_service.dart';
import 'package:novel/features/plugin_repos/data/repo_names.dart';

void main() {
  late AppDatabase source;
  late BackupService sourceService;

  setUp(() {
    source = AppDatabase.forTesting(NativeDatabase.memory());
    sourceService = BackupService(source);
  });
  tearDown(() => source.close());

  /// Seeds a library novel with two chapters (one read + bookmarked with a
  /// scroll position), a category link, and a history entry.
  Future<void> seed(AppDatabase db) async {
    final novelId = await db
        .into(db.novels)
        .insert(
          NovelsCompanion.insert(
            sourceId: 'src',
            url: '/novel/1',
            title: 'The Iron Vow',
            author: const Value('Someone'),
            language: const Value('ar'),
            inLibrary: const Value(true),
            dateAddedToLibrary: Value(DateTime(2024, 1, 2)),
          ),
        );
    final ch1 = await db
        .into(db.chapters)
        .insert(
          ChaptersCompanion.insert(
            novelId: novelId,
            url: '/c1',
            name: 'Chapter 1',
            chapterNumber: const Value(1),
            isRead: const Value(true),
            isBookmarked: const Value(true),
            scrollPosition: const Value(0.42),
            lastReadAt: Value(DateTime(2024, 5, 1)),
          ),
        );
    await db
        .into(db.chapters)
        .insert(
          ChaptersCompanion.insert(
            novelId: novelId,
            url: '/c2',
            name: 'Chapter 2',
            chapterNumber: const Value(2),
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
    await db
        .into(db.historyEntries)
        .insert(
          HistoryEntriesCompanion.insert(
            chapterId: ch1,
            readAt: DateTime(2024, 5, 1),
          ),
        );
    await db
        .into(db.pluginRepos)
        .insert(
          PluginReposCompanion.insert(url: 'https://example.test/index.json'),
        );
    await db
        .into(db.appSettings)
        .insert(
          AppSettingsCompanion.insert(key: 'app_theme_mode', value: 'dark'),
        );
  }

  test('round-trips library, reading state, history and settings', () async {
    await seed(source);
    final bytes = await sourceService.exportToBytes();

    // Restore into a DIFFERENT, empty database — ids will not line up, so
    // this also proves identity is natural-key based.
    final target = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(target.close);
    // Give the target a decoy row so the source's ids can't coincide.
    await target
        .into(target.novels)
        .insert(
          NovelsCompanion.insert(sourceId: 'other', url: '/x', title: 'Decoy'),
        );

    final summary = await BackupService(target).restoreFromBytes(bytes);

    expect(summary.novels, 1);
    expect(summary.chapters, 2);
    expect(summary.history, 1);
    expect(summary.repos, 1);

    final novel = await (target.select(
      target.novels,
    )..where((t) => t.url.equals('/novel/1'))).getSingle();
    expect(novel.title, 'The Iron Vow');
    expect(novel.inLibrary, isTrue);
    expect(novel.language, 'ar');
    expect(novel.dateAddedToLibrary, DateTime(2024, 1, 2));

    final chapters = await (target.select(
      target.chapters,
    )..where((t) => t.novelId.equals(novel.id))).get();
    expect(chapters, hasLength(2));
    final c1 = chapters.firstWhere((c) => c.url == '/c1');
    expect(c1.isRead, isTrue);
    expect(c1.isBookmarked, isTrue);
    expect(c1.scrollPosition, closeTo(0.42, 1e-9));

    // Category was recreated by NAME and relinked.
    final cats = await target.select(target.categories).get();
    expect(cats.map((c) => c.name), contains('Reading'));
    expect(await target.select(target.novelCategories).get(), hasLength(1));

    // Settings restored.
    final theme = await (target.select(
      target.appSettings,
    )..where((t) => t.key.equals('app_theme_mode'))).getSingle();
    expect(theme.value, 'dark');

    // The decoy survived — restore is additive, never destructive.
    expect(await target.select(target.novels).get(), hasLength(2));
  });

  test('restoring an OLD backup never un-reads a finished chapter', () async {
    await seed(source);
    // Back up while /c2 is unread...
    final bytes = await sourceService.exportToBytes();
    // ...then read /c2 on the device.
    await (source.update(source.chapters)..where((t) => t.url.equals('/c2')))
        .write(const ChaptersCompanion(isRead: Value(true)));

    await sourceService.restoreFromBytes(bytes);

    final c2 = await (source.select(
      source.chapters,
    )..where((t) => t.url.equals('/c2'))).getSingle();
    expect(c2.isRead, isTrue, reason: 'OR-merge must not regress read state');
  });

  test('restoring an OLD backup never rolls reading time back', () async {
    await seed(source);
    final bytes = await sourceService.exportToBytes();
    // Read /c1 again on the device after the backup was taken.
    await (source.update(source.chapters)..where((t) => t.url.equals('/c1')))
        .write(ChaptersCompanion(lastReadAt: Value(DateTime(2024, 6, 1))));

    await sourceService.restoreFromBytes(bytes);

    final c1 = await (source.select(
      source.chapters,
    )..where((t) => t.url.equals('/c1'))).getSingle();
    expect(c1.lastReadAt, DateTime(2024, 6, 1));
  });

  test('a NEWER reading time in the backup is taken', () async {
    await seed(source);
    final json = await sourceService.buildBackupJson();
    final chapters = (json['novels'] as List).first['chapters'] as List;
    (chapters.firstWhere((c) => c['url'] == '/c1') as Map)['lastReadAt'] =
        DateTime(2024, 9, 9).toIso8601String();

    await sourceService.restoreFromJson(json);

    final c1 = await (source.select(
      source.chapters,
    )..where((t) => t.url.equals('/c1'))).getSingle();
    expect(c1.lastReadAt, DateTime(2024, 9, 9));
  });

  test(
    'a backup without dateAddedToLibrary keeps the novel in Updates',
    () async {
      // The Updates feed shows chapters fetched AFTER the novel joined the
      // library. A null date makes that comparison NULL, so overwriting the
      // device's date with the backup's null hid the novel from Updates
      // for good.
      await seed(source);
      final json = await sourceService.buildBackupJson();
      (json['novels'] as List).first['dateAddedToLibrary'] = null;

      await sourceService.restoreFromJson(json);

      final novel = await (source.select(
        source.novels,
      )..where((t) => t.url.equals('/novel/1'))).getSingle();
      expect(novel.dateAddedToLibrary, DateTime(2024, 1, 2));
    },
  );

  test('a library novel restored with no date at all is given one', () async {
    await seed(source);
    final json = await sourceService.buildBackupJson();
    (json['novels'] as List).first['dateAddedToLibrary'] = null;
    final target = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(target.close);

    await BackupService(target).restoreFromJson(json);

    final novel = await (target.select(
      target.novels,
    )..where((t) => t.url.equals('/novel/1'))).getSingle();
    expect(novel.inLibrary, isTrue);
    expect(
      novel.dateAddedToLibrary,
      isNotNull,
      reason: 'a library novel with no date never appears in Updates',
    );
  });

  test("this device's chapter order and first-seen dates survive", () async {
    // `sourceOrder` is the source's CURRENT order and `dateFetch` is
    // when this device first saw the chapter, which is what Updates is
    // built from. An older backup describes neither.
    await seed(source);
    final bytes = await sourceService.exportToBytes();
    await (source.update(
      source.chapters,
    )..where((t) => t.url.equals('/c2'))).write(
      ChaptersCompanion(
        sourceOrder: const Value(7),
        dateFetch: Value(DateTime(2024, 8, 1)),
      ),
    );

    await sourceService.restoreFromBytes(bytes);

    final c2 = await (source.select(
      source.chapters,
    )..where((t) => t.url.equals('/c2'))).getSingle();
    expect(c2.sourceOrder, 7);
    expect(c2.dateFetch, DateTime(2024, 8, 1));
  });

  test('restore is idempotent - running it twice adds nothing', () async {
    await seed(source);
    final bytes = await sourceService.exportToBytes();
    final target = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(target.close);
    final svc = BackupService(target);

    await svc.restoreFromBytes(bytes);
    final second = await svc.restoreFromBytes(bytes);

    expect(second.novels, 0);
    expect(second.chapters, 0);
    expect(second.history, 0, reason: 'duplicate history must be skipped');
    expect(await target.select(target.novels).get(), hasLength(1));
    expect(await target.select(target.chapters).get(), hasLength(2));
    expect(await target.select(target.historyEntries).get(), hasLength(1));
  });

  test("a repository's per-language names survive a backup", () async {
    const hibrAr = 'حبر'; // حبر
    await source
        .into(source.pluginRepos)
        .insert(
          PluginReposCompanion.insert(
            url: 'https://example.test/hibr/index.min.json',
            name: const Value('Hibr'),
            localizedNames: Value(encodeRepoNames({'ar': hibrAr})),
          ),
        );
    await source
        .into(source.pluginRepos)
        .insert(
          PluginReposCompanion.insert(
            url: 'https://example.test/plain/index.min.json',
            name: const Value('Plain'),
          ),
        );

    // Written only where there are names, so a backup of repositories
    // without them looks exactly as it did before.
    final json = await sourceService.buildBackupJson();
    final repos = (json['repos'] as List).cast<Map<String, dynamic>>();
    expect(repos.firstWhere((r) => r['name'] == 'Hibr')['names'], {
      'ar': hibrAr,
    });
    expect(
      repos.firstWhere((r) => r['name'] == 'Plain'),
      isNot(contains('names')),
    );

    final target = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(target.close);
    await BackupService(
      target,
    ).restoreFromBytes(await sourceService.exportToBytes());
    final restored = {
      for (final r in await target.select(target.pluginRepos).get()) r.name: r,
    };
    expect(restored['Hibr']!.displayNameIn('ar'), hibrAr);
    expect(restored['Plain']!.localizedNames, isNull);
  });

  test('never writes plugin jsCode or cookies into the backup', () async {
    await source
        .into(source.plugins)
        .insert(
          PluginsCompanion.insert(
            id: 'src',
            name: 'Source',
            language: 'ar',
            version: '1.0.0',
            repoUrl: 'https://example.test/index.json',
            jsCode: 'SUPER_SECRET_PLUGIN_BODY',
          ),
        );
    final json = await sourceService.buildBackupJson();
    final encoded = json.toString();

    expect(encoded, isNot(contains('SUPER_SECRET_PLUGIN_BODY')));
    expect(encoded.toLowerCase(), isNot(contains('cf_clearance')));
    // ...but the coordinates needed to reinstall it ARE there.
    final plugins = json['plugins'] as List;
    expect(plugins.single, containsPair('id', 'src'));
    expect(plugins.single, containsPair('version', '1.0.0'));
  });

  test('reports plugins the backup needs that are not installed', () async {
    await seed(source);
    final bytes = await sourceService.exportToBytes();
    final target = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(target.close);

    final summary = await BackupService(target).restoreFromBytes(bytes);
    expect(summary.missingPlugins, ['src']);
  });

  test('refuses a backup from a newer app version', () async {
    expect(
      () => sourceService.restoreFromJson({
        'formatVersion': kBackupFormatVersion + 1,
      }),
      throwsA(isA<BackupFormatException>()),
    );
  });

  test('rejects a file that is not a Waraq backup', () async {
    expect(
      () => sourceService.restoreFromBytes(const [1, 2, 3, 4, 5]),
      throwsA(isA<BackupFormatException>()),
    );
  });
}
