// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// The Updates screen: what it lists, how it looks while an update runs,
// selection and its actions, and the failures banner.

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:novel/core/database/database.dart';
import 'package:novel/core/database/database_provider.dart';
import 'package:novel/core/notifications/notification_routes.dart';
import 'package:novel/core/settings/app_settings_service.dart';
import 'package:novel/features/downloads/data/download_service.dart';
import 'package:novel/features/updates/data/library_update_controller.dart';
import 'package:novel/features/updates/data/library_update_foreground_service.dart';
import 'package:novel/features/updates/data/update_error_log.dart';
import 'package:novel/features/updates/data/updates_providers.dart';
import 'package:novel/features/updates/ui/updates_screen.dart';
import 'package:novel/l10n/app_localizations_delegates.dart';
import 'package:novel/l10n/generated/app_localizations.dart';

import '../../support/fake_library_update_controller.dart';

final _addedAt = DateTime(2026, 1, 1);

class _NoForeground implements LibraryUpdateForegroundService {
  @override
  Future<void> show({
    required String title,
    required String text,
    required int done,
    required int total,
    required String cancelLabel,
    required String channelName,
  }) async {}

  @override
  Future<void> stop() async {}

  @override
  void onCancel(VoidCallback? handler) {}
}

void main() {
  late AppDatabase db;
  late FakeLibraryUpdateController controller;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    controller = FakeLibraryUpdateController(const LibraryUpdateState.idle());
  });
  tearDown(() => db.close());

  Future<int> novel(String title, {bool inLibrary = true}) => db
      .into(db.novels)
      .insert(
        NovelsCompanion.insert(
          sourceId: 'src',
          url: 'https://x.test/$title',
          title: title,
          inLibrary: Value(inLibrary),
          dateAddedToLibrary: Value(_addedAt),
        ),
      );

  Future<int> chapter(
    int novelId,
    String name, {
    required DateTime fetched,
    bool read = false,
  }) => db
      .into(db.chapters)
      .insert(
        ChaptersCompanion.insert(
          novelId: novelId,
          url: 'https://x.test/$novelId/$name',
          name: name,
          dateFetch: Value(fetched),
          isRead: Value(read),
        ),
      );

  Future<void> pump(WidgetTester tester) async {
    final router = GoRouter(
      routes: [
        GoRoute(path: '/', builder: (_, _) => const UpdatesScreen()),
        GoRoute(
          path: kUpdateErrorsRoute,
          builder: (_, _) => const Scaffold(body: Text('errors screen')),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          updatesCutoffProvider.overrideWithValue(DateTime(2025)),
          downloadStatusesProvider.overrideWith(
            (ref) => Stream.value(const <int, DownloadStatus>{}),
          ),
          libraryUpdateControllerProvider.overrideWith(() => controller),
          libraryUpdateForegroundServiceProvider.overrideWithValue(
            _NoForeground(),
          ),
        ],
        child: MaterialApp.router(
          localizationsDelegates: kAppLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> unmount(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
  }

  testWidgets('empty: a library with no new chapters', (tester) async {
    final outside = await novel('Not saved', inLibrary: false);
    await chapter(outside, 'Ignored', fetched: DateTime(2026, 3, 1));
    await pump(tester);
    expect(find.text('No new chapters'), findsOneWidget);
    expect(find.text('Ignored'), findsNothing);
    await unmount(tester);
  });

  testWidgets('lists new chapters, read ones too, never the backlog', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final n = await novel('Iron Vow');
    await chapter(n, 'Backlog', fetched: DateTime(2025, 12, 1));
    await chapter(n, 'Chapter A', fetched: DateTime(2026, 2, 1), read: true);
    await chapter(n, 'Chapter B', fetched: DateTime(2026, 3, 1));
    await pump(tester);

    // Different days, so two plain rows, each under its own day's line.
    expect(find.textContaining('new chapters'), findsNothing);

    expect(find.text('Backlog'), findsNothing);
    expect(find.text('Chapter A'), findsOneWidget);
    expect(find.text('Chapter B'), findsOneWidget);
    // Only the unread row is announced as unread — the mark is not
    // colour alone.
    String rowLabel(String name) => tester
        .getSemantics(
          find.ancestor(of: find.text(name), matching: find.byType(ListTile)),
        )
        .label;
    expect(rowLabel('Chapter B'), contains('Unread'));
    expect(rowLabel('Chapter A'), isNot(contains('Unread')));
    await unmount(tester);
    semantics.dispose();
  });

  testWidgets('long-press selects; Mark as read writes and exits', (
    tester,
  ) async {
    final n = await novel('Iron Vow');
    final id = await chapter(n, 'Unread one', fetched: DateTime(2026, 3, 1));
    await pump(tester);

    await tester.longPress(find.text('Unread one'));
    await tester.pumpAndSettle();
    expect(find.text('1 selected'), findsOneWidget);

    await tester.tap(find.text('Mark as read'));
    await tester.pumpAndSettle();
    final row = await (db.select(
      db.chapters,
    )..where((t) => t.id.equals(id))).getSingle();
    expect(row.isRead, isTrue);
    expect(find.text('1 selected'), findsNothing);
    await unmount(tester);
  });

  testWidgets('Select all and Invert', (tester) async {
    final n = await novel('Iron Vow');
    await chapter(n, 'Chapter A', fetched: DateTime(2026, 3, 1));
    await chapter(n, 'Chapter B', fetched: DateTime(2026, 3, 2));
    await chapter(n, 'Chapter C', fetched: DateTime(2026, 3, 3));
    await pump(tester);
    // Three different days: three plain rows.
    await tester.longPress(find.text('Chapter A'));
    await tester.pumpAndSettle();

    // Select all is a word on the bar now, not hidden in the overflow.
    await tester.tap(find.text('Select all'));
    await tester.pumpAndSettle();
    expect(find.text('3 selected'), findsOneWidget);

    await tester.tap(find.text('Chapter A'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('More'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Invert selection'));
    await tester.pumpAndSettle();
    expect(find.text('1 selected'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('pulling while selecting does not start an update', (
    tester,
  ) async {
    final n = await novel('Iron Vow');
    await chapter(n, 'Chapter A', fetched: DateTime(2026, 3, 1));
    await pump(tester);
    await tester.longPress(find.text('Chapter A'));
    await tester.pumpAndSettle();
    await tester.fling(find.text('Chapter A'), const Offset(0, 400), 1000);
    await tester.pumpAndSettle();
    expect(controller.started, isEmpty);
    await unmount(tester);
  });

  testWidgets('Back ends the selection instead of leaving', (tester) async {
    final n = await novel('Iron Vow');
    await chapter(n, 'Unread one', fetched: DateTime(2026, 3, 1));
    await pump(tester);
    await tester.longPress(find.text('Unread one'));
    await tester.pumpAndSettle();

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('1 selected'), findsNothing);
    expect(find.text('Unread one'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('the refresh button starts a library update', (tester) async {
    await pump(tester);
    await tester.tap(find.byIcon(Icons.refresh));
    await tester.pumpAndSettle();
    expect(controller.started, hasLength(1));
    expect(controller.started.single.categoryId, isNull);
    expect(controller.started.single.isExplicit, isFalse);
    await unmount(tester);
  });

  testWidgets('while running: count in the subtitle, Stop cancels', (
    tester,
  ) async {
    controller = FakeLibraryUpdateController(
      const LibraryUpdateState.running(
        LibraryUpdateProgress(done: 3, total: 10, current: ['x']),
      ),
    );
    await pump(tester);
    expect(find.text('Checking 3 of 10'), findsOneWidget);
    expect(find.byIcon(Icons.refresh), findsNothing);
    await tester.tap(find.byTooltip('Stop checking'));
    await tester.pump();
    expect(controller.cancels, 1);
    await unmount(tester);
  });

  testWidgets('failures banner opens the errors screen', (tester) async {
    await AppSettingsService(db).setUpdateErrorLog(
      UpdateErrorLog(
        at: DateTime(2026, 3, 1),
        failures: const [
          UpdateFailure(
            novelId: 1,
            novelTitle: 'Gone',
            sourceId: 'src',
            kind: UpdateErrorKind.connection,
          ),
        ],
      ),
    );
    await pump(tester);
    expect(find.text('1 novel could not be checked'), findsOneWidget);
    await tester.tap(find.text('View'));
    await tester.pumpAndSettle();
    expect(find.text('errors screen'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('Dismiss puts the banner away until a DIFFERENT novel fails', (
    tester,
  ) async {
    // The report from the phone: the banner over sources the user keeps
    // knowingly (dead, Cloudflare-walled) never went away — every refresh
    // failed them again.
    UpdateFailure failure(int id) => UpdateFailure(
      novelId: id,
      novelTitle: 'Novel $id',
      sourceId: 'dead',
      kind: UpdateErrorKind.connection,
    );
    final settings = AppSettingsService(db);
    Future<void> logged(DateTime at, List<UpdateFailure> failures) async {
      await tester.runAsync(
        () => settings.setUpdateErrorLog(
          UpdateErrorLog(at: at, failures: failures),
        ),
      );
      await tester.pumpAndSettle();
    }

    await settings.setUpdateErrorLog(
      UpdateErrorLog(at: DateTime(2026, 3, 1), failures: [failure(1)]),
    );
    await pump(tester);
    expect(find.text('1 novel could not be checked'), findsOneWidget);
    expect(find.byTooltip('Update errors'), findsNothing);

    await tester.tap(find.text('Dismiss'));
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pumpAndSettle();
    expect(find.text('1 novel could not be checked'), findsNothing);
    // Still reachable, quietly.
    expect(find.byTooltip('Update errors'), findsOneWidget);

    // The next update fails the same novel again: nothing new to say.
    await logged(DateTime(2026, 3, 2), [failure(1)]);
    expect(find.text('1 novel could not be checked'), findsNothing);

    // A novel that had been fine starts failing: that is news.
    await logged(DateTime(2026, 3, 3), [failure(1), failure(2)]);
    expect(find.text('2 novels could not be checked'), findsOneWidget);
    expect(find.byTooltip('Update errors'), findsNothing);

    // Everything recovers: no banner, and no shortcut to an empty list.
    await logged(DateTime(2026, 3, 4), const []);
    expect(find.byType(MaterialBanner), findsNothing);
    expect(find.byTooltip('Update errors'), findsNothing);
    await unmount(tester);
  });

  test('isChapterNew compares dateUpload with the previous refresh', () {
    final row = (
      chapter: ChapterEntity(
        id: 1,
        novelId: 1,
        url: 'u',
        name: 'n',
        dateUpload: DateTime(2026, 3, 2),
        isRead: false,
        isBookmarked: false,
        scrollPosition: 0,
      ),
      novel: NovelEntity(
        id: 1,
        sourceId: 's',
        url: 'u',
        title: 't',
        inLibrary: true,
        unreadCount: 0,
        isManga: false,
      ),
    );
    expect(isChapterNew(row, DateTime(2026, 3, 1)), isTrue);
    expect(isChapterNew(row, DateTime(2026, 3, 3)), isFalse);
    expect(isChapterNew(row, null), isFalse);
  });

  // Keep the service import honest: the screen and the engine share the
  // progress type.
  test('progress values compare by value', () {
    expect(
      const LibraryUpdateProgress(done: 1, total: 2, current: ['a']),
      const LibraryUpdateProgress(done: 1, total: 2, current: ['a']),
    );
  });

  group('packs', () {
    testWidgets('a long-press on a pack picks all its chapters', (
      tester,
    ) async {
      final n = await novel('Iron Vow');
      await chapter(n, 'Chapter A', fetched: DateTime(2026, 3, 1));
      await chapter(n, 'Chapter B', fetched: DateTime(2026, 3, 1));
      await pump(tester);
      await tester.longPress(find.text('Iron Vow'));
      await tester.pumpAndSettle();
      expect(find.text('2 selected'), findsOneWidget);
      // Tapping the pack again clears it.
      await tester.tap(find.text('Iron Vow'));
      await tester.pumpAndSettle();
      expect(find.textContaining('selected'), findsNothing);
      await unmount(tester);
    });

    testWidgets('one new chapter stays a plain row', (tester) async {
      final n = await novel('Iron Vow');
      await chapter(n, 'Only one', fetched: DateTime(2026, 3, 1));
      await pump(tester);
      expect(find.text('Only one'), findsOneWidget);
      expect(find.textContaining('new chapter'), findsNothing);
      await unmount(tester);
    });
  });
}
