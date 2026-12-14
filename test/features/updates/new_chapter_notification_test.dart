// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// What the library sweep tells you about.
//
// The interesting logic is the definition of "new". It is derived from
// `dateFetch`, which `upsertChapters` sets on INSERT ONLY — so a
// re-fetch of an unchanged chapter must not count, and a novel whose
// chapters are being fetched for the FIRST time must not report its
// entire backlog as news. Both of those are silent when wrong: the user
// simply gets a notification that is either missing or absurd, and
// neither shows up as an error anywhere.

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:novel/core/database/database.dart';
import 'package:novel/core/plugins/plugin_service.dart';
import 'package:novel/core/settings/app_settings_service.dart';
import 'package:novel/features/updates/data/updates_providers.dart';

import '../../support/fake_notification_service.dart';

/// Returns whatever chapter list it is told to, per novel URL.
class _FakePlugins implements PluginService {
  _FakePlugins(this.chaptersByUrl);

  final Map<String, List<Map<String, dynamic>>> chaptersByUrl;
  final Set<String> failFor = {};

  @override
  Future<Map<String, dynamic>> getNovelDetails(
    String sourceId,
    String url,
  ) async {
    if (failFor.contains(url)) throw Exception('source down');
    // No title: a refresh now takes the source's title, and a placeholder
    // here would rename every seeded novel.
    return {'chapters': chaptersByUrl[url] ?? const []};
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName} not faked');
}

void main() {
  late AppDatabase db;
  late FakeNotificationService notifier;

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    notifier = FakeNotificationService();
    // These tests are about what gets ANNOUNCED. Smart update (on by
    // default, as in Mihon) would skip every seeded novel for its unread
    // chapters; it has its own tests in library_refresh_service_test.
    await AppSettingsService(db).setSmartUpdateRules(const {});
  });
  tearDown(() => db.close());

  Future<int> addLibraryNovel(String url, String title) => db
      .into(db.novels)
      .insert(
        NovelsCompanion.insert(
          sourceId: 'src',
          url: url,
          title: title,
          inLibrary: const Value(true),
        ),
      );

  Future<void> seedChapters(int novelId, List<String> names) async {
    for (var i = 0; i < names.length; i++) {
      await db
          .into(db.chapters)
          .insert(
            ChaptersCompanion.insert(
              novelId: novelId,
              url: 'https://x.test/n/${names[i]}',
              name: names[i],
            ),
          );
    }
  }

  List<Map<String, dynamic>> raw(List<String> names) => [
    for (final n in names) {'url': 'https://x.test/n/$n', 'name': n},
  ];

  LibraryRefreshService build(_FakePlugins plugins) => LibraryRefreshService(
    db: db,
    service: plugins,
    settings: AppSettingsService(db),
    notifications: notifier,
  );

  test('chapters added since the sweep started are announced', () async {
    final id = await addLibraryNovel('https://x.test/n', 'The Iron Vow');
    await seedChapters(id, ['One', 'Two']);

    final service = build(
      _FakePlugins({
        'https://x.test/n': raw(['One', 'Two', 'Three', 'Four']),
      }),
    );
    await service.refreshAll(notify: true);

    expect(notifier.newChapters, hasLength(1));
    expect(notifier.newChapters.single.title, 'The Iron Vow');
    expect(notifier.newChapters.single.names, ['Three', 'Four']);
    expect(notifier.newChapters.single.total, 2);
    expect(notifier.summaries.single, (novels: 1, chapters: 2));
  });

  test('a sweep that finds nothing new says nothing at all', () async {
    // The single most important negative: re-fetching the SAME chapters
    // must not re-announce them, or every scheduled check becomes a
    // notification and the feature gets turned off within a day.
    final id = await addLibraryNovel('https://x.test/n', 'The Iron Vow');
    await seedChapters(id, ['One', 'Two']);

    final service = build(
      _FakePlugins({
        'https://x.test/n': raw(['One', 'Two']),
      }),
    );
    await service.refreshAll(notify: true);

    expect(notifier.newChapters, isEmpty);
    expect(notifier.summaries, isEmpty);
  });

  test("a novel's FIRST fetch is a backlog, not news", () async {
    // A library novel that has never been opened has no chapter rows.
    // Its first sweep inserts all of them, and "847 new chapters" is
    // not something anyone wants on their lock screen.
    await addLibraryNovel('https://x.test/n', 'Never Opened');

    final service = build(
      _FakePlugins({
        'https://x.test/n': raw(['One', 'Two', 'Three']),
      }),
    );
    await service.refreshAll(notify: true);

    expect(notifier.newChapters, isEmpty);
    expect(notifier.summaries, isEmpty);
  });

  test('several novels collapse under one summary', () async {
    final a = await addLibraryNovel('https://x.test/a', 'Novel A');
    final b = await addLibraryNovel('https://x.test/b', 'Novel B');
    await seedChapters(a, ['A1']);
    await seedChapters(b, ['B1']);

    final service = build(
      _FakePlugins({
        'https://x.test/a': raw(['A1', 'A2']),
        'https://x.test/b': raw(['B1', 'B2', 'B3']),
      }),
    );
    await service.refreshAll(notify: true);

    expect(notifier.newChapters, hasLength(2));
    // One summary for the lot, carrying the totals.
    expect(notifier.summaries.single, (novels: 2, chapters: 3));
  });

  test('nothing is posted unless the caller asked for it', () async {
    // Pull-to-refresh passes notify: false — the user is looking at the
    // screen that is about to show the answer.
    final id = await addLibraryNovel('https://x.test/n', 'The Iron Vow');
    await seedChapters(id, ['One']);

    final service = build(
      _FakePlugins({
        'https://x.test/n': raw(['One', 'Two']),
      }),
    );
    await service.refreshAll();

    expect(notifier.newChapters, isEmpty);
    expect(notifier.progress, isEmpty);
  });

  test('the progress notification is cleared when the sweep ends', () async {
    // An ongoing notification that outlives its task is stuck in the
    // shade until the app is force-stopped.
    final id = await addLibraryNovel('https://x.test/n', 'The Iron Vow');
    await seedChapters(id, ['One']);

    final service = build(
      _FakePlugins({
        'https://x.test/n': raw(['One']),
      }),
    );
    await service.refreshAll(notify: true);

    expect(notifier.progress, isNotEmpty);
    expect(notifier.cancelled, contains(-101));
  });

  test('turning the setting off silences it', () async {
    final id = await addLibraryNovel('https://x.test/n', 'The Iron Vow');
    await seedChapters(id, ['One']);
    await AppSettingsService(db).setNotifyNewChapters(false);

    final service = build(
      _FakePlugins({
        'https://x.test/n': raw(['One', 'Two']),
      }),
    );
    await service.refreshAll(notify: true);

    expect(notifier.newChapters, isEmpty);
  });

  test('a failed source is reported once, not per novel', () async {
    final a = await addLibraryNovel('https://x.test/a', 'Novel A');
    await seedChapters(a, ['A1']);
    final plugins = _FakePlugins({
      'https://x.test/a': raw(['A1']),
    })..failFor.add('https://x.test/a');

    await build(plugins).refreshAll(notify: true);

    expect(notifier.sweepFailures, [1]);
  });
}
