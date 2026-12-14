// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// The library update engine: which novels it checks, how it runs them,
// how it stops, and what it leaves behind.

import 'dart:async';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:novel/core/database/database.dart';
import 'package:novel/core/plugins/plugin_service.dart';
import 'package:novel/core/settings/app_settings_service.dart';
import 'package:novel/core/settings/update_preferences.dart';
import 'package:novel/features/downloads/data/download_service.dart'
    show queueDownloads;
import 'package:novel/features/updates/data/library_update_rules.dart';
import 'package:novel/features/updates/data/update_error_log.dart';
import 'package:novel/features/updates/data/update_lease.dart';
import 'package:novel/features/updates/data/updates_providers.dart';

import '../../support/fake_notification_service.dart';

/// Answers per novel URL, records concurrency, can hold a call open.
class _FakePlugins implements PluginService {
  final Map<String, List<Map<String, dynamic>>> chaptersByUrl = {};
  final Map<String, Object> failFor = {};

  /// The title the source gives a novel, when a test sets one.
  final Map<String, String> titleByUrl = {};
  final List<String> calls = [];
  final Map<String, int> _activeBySource = {};
  int active = 0;
  int maxActive = 0;
  int maxActivePerSource = 0;
  Duration delay = Duration.zero;

  /// Called when a call starts — lets a test act mid-update.
  void Function(String url)? onCall;

  @override
  Future<Map<String, dynamic>> getNovelDetails(
    String sourceId,
    String url,
  ) async {
    calls.add(url);
    active++;
    final perSource = (_activeBySource[sourceId] ?? 0) + 1;
    _activeBySource[sourceId] = perSource;
    if (active > maxActive) maxActive = active;
    if (perSource > maxActivePerSource) maxActivePerSource = perSource;
    onCall?.call(url);
    try {
      await Future<void>.delayed(delay);
      final failure = failFor[url];
      if (failure != null) throw failure;
      // No title: a refresh now takes the source's title, and a placeholder
      // here would rename every seeded novel.
      return {
        if (titleByUrl[url] != null) 'title': titleByUrl[url],
        'chapters': chaptersByUrl[url] ?? const [],
      };
    } finally {
      active--;
      _activeBySource[sourceId] = perSource - 1;
    }
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName} not faked');
}

void main() {
  late AppDatabase db;
  late AppSettingsService settings;
  late _FakePlugins plugins;
  late FakeNotificationService notifier;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    settings = AppSettingsService(db);
    plugins = _FakePlugins();
    notifier = FakeNotificationService();
  });
  tearDown(() => db.close());

  LibraryRefreshService build({
    Future<int> Function(Iterable<int>)? queue,
    Duration heartbeat = kUpdateLeaseHeartbeat,
  }) => LibraryRefreshService(
    db: db,
    service: plugins,
    settings: settings,
    notifications: notifier,
    queueDownloads: queue,
    heartbeat: heartbeat,
  );

  /// A library novel with [read] of [total] chapters read.
  Future<int> novel(
    String name, {
    String source = 'src',
    int total = 2,
    int read = 2,
    String? status,
    bool inLibrary = true,
  }) async {
    final id = await db
        .into(db.novels)
        .insert(
          NovelsCompanion.insert(
            sourceId: source,
            url: 'https://x.test/$name',
            title: name,
            status: Value(status),
            inLibrary: Value(inLibrary),
            dateAddedToLibrary: Value(DateTime(2026)),
          ),
        );
    for (var i = 0; i < total; i++) {
      await db
          .into(db.chapters)
          .insert(
            ChaptersCompanion.insert(
              novelId: id,
              url: 'https://x.test/$name/$i',
              name: '$name $i',
              isRead: Value(i < read),
              sourceOrder: Value(i),
            ),
          );
    }
    // The source answers with what is stored, plus nothing new.
    plugins.chaptersByUrl['https://x.test/$name'] = [
      for (var i = 0; i < total; i++)
        {'url': 'https://x.test/$name/$i', 'name': '$name $i'},
    ];
    return id;
  }

  /// Makes the source report [extra] new chapters for [name].
  void release(String name, int existing, int extra) {
    plugins.chaptersByUrl['https://x.test/$name'] = [
      for (var i = 0; i < existing + extra; i++)
        {'url': 'https://x.test/$name/$i', 'name': '$name $i'},
    ];
  }

  Future<void> categorize(int novelId, int categoryId) => db
      .into(db.novelCategories)
      .insert(
        NovelCategoriesCompanion.insert(
          novelId: novelId,
          categoryId: categoryId,
        ),
      );

  Future<int> category(String name) =>
      db.into(db.categories).insert(CategoriesCompanion.insert(name: name));

  group('metadata', () {
    test('the title follows the source, a missing one is kept', () async {
      // Saved while a plugin mis-decoded it; the source now sends it right.
      final fixed = await novel('fixed');
      await (db.update(db.novels)..where((t) => t.id.equals(fixed))).write(
        const NovelsCompanion(title: Value('An Extra&#8217;s POV')),
      );
      plugins.titleByUrl['https://x.test/fixed'] = 'An Extra\u2019s POV';
      final kept = await novel('kept');

      await build().refreshAll();

      Future<String> titleOf(int id) async => (await (db.select(
        db.novels,
      )..where((t) => t.id.equals(id))).getSingle()).title;
      expect(await titleOf(fixed), 'An Extra\u2019s POV');
      expect(await titleOf(kept), 'kept', reason: 'no title sent: unchanged');
    });
  });

  group('running', () {
    test('sources run in parallel, at most 3, one novel per source', () async {
      plugins.delay = const Duration(milliseconds: 20);
      for (var s = 0; s < 5; s++) {
        for (var n = 0; n < 2; n++) {
          await novel('s${s}n$n', source: 'source$s');
        }
      }
      final result = await build().refreshAll();
      expect(result.succeeded, 10);
      expect(plugins.maxActive, 3);
      expect(plugins.maxActivePerSource, 1);
    });

    test('progress counts up to the total and ends idle', () async {
      await novel('a');
      await novel('b');
      final seen = <LibraryUpdateProgress>[];
      await build().run(
        const LibraryUpdateRequest.library(),
        onProgress: seen.add,
      );
      expect(seen.first.done, 0);
      expect(seen.first.total, 2);
      expect(seen.last.done, 2);
      expect(seen.last.current, isEmpty);
    });

    test('a second update while one runs is refused, untouched', () async {
      await novel('a');
      final other = UpdateLease(db);
      expect(await other.acquire(), isTrue);
      final result = await build().refreshAll();
      expect(result.alreadyRunning, isTrue);
      expect(plugins.calls, isEmpty);
    });

    test('the lease is free again afterwards, even after a failure', () async {
      await novel('a');
      plugins.failFor['https://x.test/a'] = Exception('down');
      await build().refreshAll();
      expect(await UpdateLease.isHeld(db), isFalse);
    });

    test('cancel stops before the next novel; the lease is freed', () async {
      for (final n in ['a', 'b', 'c']) {
        await novel(n);
      }
      final service = build();
      plugins.onCall = (_) => service.cancel();
      final result = await service.refreshAll();
      expect(result.cancelled, isTrue);
      expect(plugins.calls, hasLength(1));
      expect(await UpdateLease.isHeld(db), isFalse);
    });

    test('a cancel requested on the lease (another engine) stops it', () async {
      plugins.delay = const Duration(milliseconds: 30);
      for (final n in ['a', 'b', 'c', 'd']) {
        await novel(n);
      }
      plugins.onCall = (url) {
        if (url.endsWith('/a')) unawaited(UpdateLease.requestCancel(db));
      };
      final result = await build(
        heartbeat: const Duration(milliseconds: 5),
      ).refreshAll();
      expect(result.cancelled, isTrue);
      expect(plugins.calls.length, lessThan(4));
    });

    test('a cancel before the run starts is honoured, not reset', () async {
      // The controller makes the token before the run acquires the lease;
      // a Cancel tapped in between used to be wiped by the run's start.
      await novel('a');
      final token = UpdateCancelToken()..cancel();
      final result = await build().run(
        const LibraryUpdateRequest.library(),
        cancelToken: token,
      );
      expect(result.cancelled, isTrue);
      expect(plugins.calls, isEmpty);
      expect(await UpdateLease.isHeld(db), isFalse);
    });

    test('a cancelled run announces nothing', () async {
      await novel('a');
      await novel('b');
      release('a', 2, 1);
      plugins.failFor['https://x.test/b'] = Exception('down');
      final service = build();
      plugins.onCall = (url) {
        if (url.endsWith('/b')) service.cancel();
      };
      await service.refreshAll(notify: true);
      expect(notifier.newChapters, isEmpty);
      expect(notifier.sweepFailures, isEmpty);
    });

    test('a run that lost its lease leaves the log to the new owner', () async {
      plugins.delay = const Duration(milliseconds: 40);
      await novel('a');
      await novel('b');
      plugins.failFor['https://x.test/a'] = Exception('down');
      plugins.onCall = (url) {
        if (url.endsWith('/a')) {
          // Another engine took the lease (this run looked stale to it).
          unawaited(
            db.customStatement(
              "UPDATE app_settings SET value = "
              "'{\"owner\":\"other\",\"hb\":${DateTime.now().millisecondsSinceEpoch},\"cancel\":false}' "
              "WHERE key = 'library_update_lease'",
            ),
          );
        }
      };
      await build(heartbeat: const Duration(milliseconds: 5)).refreshAll();
      expect((await settings.getUpdateErrorLog()).at, isNull);
      // ...and the new owner's lease is left alone.
      expect(await UpdateLease.isHeld(db), isTrue);
    });

    test('a novel removed from the library mid-update is skipped', () async {
      final a = await novel('a');
      final b = await novel('b');
      plugins.onCall = (url) async {
        if (url.endsWith('/a')) {
          await (db.update(db.novels)..where((t) => t.id.equals(b))).write(
            const NovelsCompanion(inLibrary: Value(false)),
          );
        }
      };
      await build().refreshAll();
      expect(plugins.calls, ['https://x.test/a']);
      expect(a, isNot(b));
    });
  });

  group('smart update', () {
    test('defaults skip unread, unstarted and completed novels', () async {
      await novel('done', read: 2);
      await novel('unread', read: 1);
      await novel('unstarted', read: 0);
      await novel('completed', status: 'completed');
      final result = await build().refreshAll();
      expect(plugins.calls, ['https://x.test/done']);
      expect(result.skipped, 3);
    });

    test('rules off: everything is checked', () async {
      await settings.setSmartUpdateRules(const {});
      await novel('unread', read: 1);
      await novel('completed', status: 'completed');
      await build().refreshAll();
      expect(plugins.calls, hasLength(2));
    });

    test(
      'a novel not due yet waits; one with no prediction does not',
      () async {
        final later = await novel('later');
        await novel('unknown');
        await (db.update(db.novels)..where((t) => t.id.equals(later))).write(
          NovelsCompanion(
            nextUpdate: Value(DateTime.now().add(const Duration(days: 5))),
          ),
        );
        await build().refreshAll();
        expect(plugins.calls, ['https://x.test/unknown']);
      },
    );

    test('explicit novels ignore smart update and scope', () async {
      final unread = await novel('unread', read: 0);
      await settings.setLibraryUpdateCategories(
        const CategoryScope(included: {99}),
      );
      await build().run(LibraryUpdateRequest.novels({unread}));
      expect(plugins.calls, ['https://x.test/unread']);
    });
  });

  group('categories', () {
    test('excluded categories are not updated', () async {
      final hidden = await category('Hidden');
      final a = await novel('a');
      await novel('b');
      await categorize(a, hidden);
      await settings.setLibraryUpdateCategories(
        CategoryScope(excluded: {hidden}),
      );
      await build().refreshAll();
      expect(plugins.calls, ['https://x.test/b']);
    });

    test('a deleted included category does not silence updates', () async {
      await novel('a');
      await settings.setLibraryUpdateCategories(
        const CategoryScope(included: {42}),
      );
      await build().refreshAll();
      expect(plugins.calls, ['https://x.test/a']);
    });

    test('a category request updates just that tab', () async {
      final reading = await category('Reading');
      final a = await novel('a');
      await novel('b');
      await categorize(a, reading);
      await build().run(LibraryUpdateRequest.category(reading));
      expect(plugins.calls, ['https://x.test/a']);
    });
  });

  group('afterwards', () {
    test('failures are logged by kind, with the plugin message', () async {
      await novel('a');
      await novel('b');
      plugins.failFor['https://x.test/a'] = PluginException(
        pluginId: 'src',
        message: 'Exception: Sea Novel lists no novels right now',
      );
      plugins.failFor['https://x.test/b'] = Exception(
        'SocketException: Failed host lookup',
      );
      final result = await build().refreshAll(notify: true);
      expect(result.failed, 2);
      final log = await settings.getUpdateErrorLog();
      expect(log.at, isNotNull);
      final byTitle = {for (final f in log.failures) f.novelTitle: f};
      expect(byTitle['a']!.kind, UpdateErrorKind.source);
      expect(byTitle['a']!.detail, 'Sea Novel lists no novels right now');
      expect(byTitle['b']!.kind, UpdateErrorKind.connection);
      expect(byTitle['b']!.detail, isNull);
      expect(notifier.sweepFailures, [2]);
    });

    test('a clean update clears the previous log', () async {
      await settings.setUpdateErrorLog(
        UpdateErrorLog(
          at: DateTime(2026),
          failures: const [
            UpdateFailure(
              novelId: 1,
              novelTitle: 'old',
              sourceId: 's',
              kind: UpdateErrorKind.other,
            ),
          ],
        ),
      );
      await novel('a');
      await build().refreshAll();
      expect((await settings.getUpdateErrorLog()).isEmpty, isTrue);
    });

    test('not announcing still logs, but posts nothing', () async {
      await novel('a');
      await novel('b');
      release('a', 2, 1);
      plugins.failFor['https://x.test/b'] = Exception('x');
      await build().run(
        const LibraryUpdateRequest.library(),
        announce: () => false,
      );
      expect(notifier.newChapters, isEmpty);
      expect(notifier.sweepFailures, isEmpty);
      expect((await settings.getUpdateErrorLog()).failures, hasLength(1));
    });

    group('download new chapters', () {
      test('off by default: nothing is queued', () async {
        await novel('a');
        release('a', 2, 2);
        await build(queue: (ids) => queueDownloads(db, ids)).refreshAll();
        expect(await db.select(db.downloads).get(), isEmpty);
      });

      test('on: the new chapters are queued, the backlog is not', () async {
        await settings.setDownloadNewChapters(true);
        await novel('a');
        release('a', 2, 2);
        // A first fetch is a backlog, not news — and not a download.
        await db
            .into(db.novels)
            .insert(
              NovelsCompanion.insert(
                sourceId: 'src',
                url: 'https://x.test/fresh',
                title: 'fresh',
                inLibrary: const Value(true),
                dateAddedToLibrary: Value(DateTime(2026)),
              ),
            );
        plugins.chaptersByUrl['https://x.test/fresh'] = [
          {'url': 'https://x.test/fresh/0', 'name': 'fresh 0'},
        ];
        await build(queue: (ids) => queueDownloads(db, ids)).refreshAll();
        final queued = await db.select(db.downloads).get();
        final chapters = {
          for (final c in await db.select(db.chapters).get()) c.id: c.name,
        };
        expect([for (final d in queued) chapters[d.chapterId]], ['a 2', 'a 3']);
      });

      test('the download scope is respected', () async {
        await settings.setDownloadNewChapters(true);
        final skip = await category('No downloads');
        final a = await novel('a');
        await categorize(a, skip);
        release('a', 2, 1);
        await settings.setDownloadNewCategories(
          CategoryScope(excluded: {skip}),
        );
        await build(queue: (ids) => queueDownloads(db, ids)).refreshAll();
        expect(await db.select(db.downloads).get(), isEmpty);
      });

      test(
        'an include list of only deleted categories downloads nothing',
        () async {
          // Unlike the update scope this one fails closed: widening to "every
          // category" would download the whole library.
          await settings.setDownloadNewChapters(true);
          await novel('a');
          release('a', 2, 1);
          await settings.setDownloadNewCategories(
            const CategoryScope(included: {77}),
          );
          await build(queue: (ids) => queueDownloads(db, ids)).refreshAll();
          expect(await db.select(db.downloads).get(), isEmpty);
        },
      );

      test('a cancelled update queues nothing', () async {
        await settings.setDownloadNewChapters(true);
        await novel('a');
        await novel('b');
        release('a', 2, 1);
        final service = build(queue: (ids) => queueDownloads(db, ids));
        plugins.onCall = (_) => service.cancel();
        await service.refreshAll();
        expect(await db.select(db.downloads).get(), isEmpty);
      });
    });
  });
}
