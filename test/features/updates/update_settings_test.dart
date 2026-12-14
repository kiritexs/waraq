// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Starting updates from the Library, and the settings that shape every
// update: smart-update rules, the category scope, downloading new
// chapters.

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:novel/core/database/database.dart';
import 'package:novel/core/database/database_provider.dart';
import 'package:novel/core/settings/app_settings_service.dart';
import 'package:novel/core/settings/update_preferences.dart';
import 'package:novel/features/downloads/ui/settings_downloads_screen.dart';
import 'package:novel/features/library/ui/library_screen.dart';
import 'package:novel/features/settings/ui/settings_notifications_screen.dart';
import 'package:novel/features/updates/data/library_update_controller.dart';
import 'package:novel/l10n/app_localizations_delegates.dart';
import 'package:novel/l10n/generated/app_localizations.dart';
import 'package:novel/widgets/app_panel.dart';

import '../../support/fake_library_update_controller.dart';
import '../../support/real_async.dart';

void main() {
  late AppDatabase db;
  late AppSettingsService settings;
  late FakeLibraryUpdateController controller;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    settings = AppSettingsService(db);
    controller = FakeLibraryUpdateController();
  });
  tearDown(() => db.close());

  Future<void> pump(WidgetTester tester, Widget home) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          libraryUpdateControllerProvider.overrideWith(() => controller),
        ],
        child: MaterialApp(
          localizationsDelegates: kAppLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: home,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Settings lists are lazy: a row below the fold does not exist until
  /// it is scrolled to.
  Future<void> scrollTo(WidgetTester tester, Finder target) =>
      tester.scrollUntilVisible(
        target,
        200,
        scrollable: find.byType(Scrollable).first,
      );

  Future<void> unmount(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
  }

  Future<int> libraryNovel(String title) => db
      .into(db.novels)
      .insert(
        NovelsCompanion.insert(
          sourceId: 'src',
          url: 'https://x.test/$title',
          title: title,
          inLibrary: const Value(true),
        ),
      );

  group('Library pull-to-refresh', () {
    testWidgets('on All: the whole library', (tester) async {
      await libraryNovel('Iron Vow');
      await pump(tester, const LibraryScreen());
      await tester.fling(find.text('Iron Vow'), const Offset(0, 400), 1000);
      await tester.pumpAndSettle();
      expect(controller.started, hasLength(1));
      expect(controller.started.single.categoryId, isNull);
      await unmount(tester);
    });

    testWidgets('on a category tab: just that category', (tester) async {
      final reading = await db
          .into(db.categories)
          .insert(CategoriesCompanion.insert(name: 'Reading'));
      final n = await libraryNovel('Iron Vow');
      await db
          .into(db.novelCategories)
          .insert(
            NovelCategoriesCompanion.insert(novelId: n, categoryId: reading),
          );
      await pump(tester, const LibraryScreen());
      await tester.tap(find.widgetWithText(Tab, 'Reading'));
      await tester.pumpAndSettle();
      await tester.fling(find.text('Iron Vow'), const Offset(0, 400), 1000);
      await tester.pumpAndSettle();
      expect(controller.started.single.categoryId, reading);
      await unmount(tester);
    });
  });

  group('Updates & notifications settings', () {
    testWidgets('smart-update rules default on and toggle off', (tester) async {
      await pump(tester, const SettingsNotificationsScreen());
      await scrollTo(tester, find.text('Skip completed novels'));
      final rowSwitch = find.descendant(
        of: find.ancestor(
          of: find.text('Skip completed novels'),
          matching: find.byType(AppListRow),
        ),
        matching: find.byWidgetPredicate((w) => w is Switch),
      );
      await tester.ensureVisible(rowSwitch);
      await tester.pumpAndSettle();
      expect(tester.widget<Switch>(rowSwitch.first).value, isTrue);
      await tester.tap(rowSwitch.first);
      await settleWithRealWork(tester);
      expect(
        await tester.runAsync(settings.getSmartUpdateRules),
        SmartUpdateRule.defaults.difference({SmartUpdateRule.skipCompleted}),
      );
      await unmount(tester);
    });

    testWidgets('categories: tap includes, tap again excludes', (tester) async {
      final reading = await db
          .into(db.categories)
          .insert(CategoriesCompanion.insert(name: 'Reading'));
      await pump(tester, const SettingsNotificationsScreen());
      await scrollTo(tester, find.text('All categories'));
      expect(find.text('All categories'), findsOneWidget);
      await tester.ensureVisible(find.text('All categories'));
      await tester.pumpAndSettle();
      // The row's subtitle — part of the same tappable row.
      await tester.tap(find.text('All categories'));
      await tester.pumpAndSettle();
      // The sheet opens at half height on a phone; the row may be below.
      await tester.ensureVisible(find.text('Reading'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Reading'));
      await settleWithRealWork(tester);
      expect(
        await tester.runAsync(settings.getLibraryUpdateCategories),
        CategoryScope(included: {reading}),
      );
      // The state is spoken, not only drawn.
      expect(
        tester
            .getSemantics(
              find.ancestor(
                of: find.text('Reading'),
                matching: find.byType(MergeSemantics),
              ),
            )
            .value,
        'Included',
      );
      await tester.tap(find.text('Reading'));
      await settleWithRealWork(tester);
      expect(
        await tester.runAsync(settings.getLibraryUpdateCategories),
        CategoryScope(excluded: {reading}),
      );
      await unmount(tester);
    });
  });

  testWidgets('downloads: the categories row appears once new-chapter '
      'downloads are on', (tester) async {
    await pump(tester, const SettingsDownloadsScreen());
    await scrollTo(tester, find.text('Download new chapters'));
    expect(find.text('All categories'), findsNothing);
    await settings.setDownloadNewChapters(true);
    await tester.pumpAndSettle();
    await scrollTo(tester, find.text('All categories'));
    expect(find.text('All categories'), findsOneWidget);
    await unmount(tester);
  });
}
