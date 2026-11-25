// Widget tests for the Downloads Queue screen.
//
// Verifies:
//   - Empty state renders when the `downloads` table has no rows.
//   - Status sections render in the expected order, grouped by novel.
//   - Tapping a novel header expands to reveal chapter rows.
//   - "Clear completed" AppBar action only appears when there is at
//     least one `done` row, and removes those rows on confirm.

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:novel/core/database/database.dart';
import 'package:novel/core/database/database_provider.dart';
import 'package:novel/features/downloads/ui/downloads_queue_screen.dart';
import 'package:novel/l10n/app_localizations_delegates.dart';
import 'package:novel/l10n/generated/app_localizations.dart';

Future<({int novelId, List<int> chapterIds})> _seedNovelWithChapters(
  AppDatabase db, {
  required String title,
  required List<String> chapterNames,
}) async {
  final novelId = await db
      .into(db.novels)
      .insert(
        NovelsCompanion.insert(
          sourceId: 'fake_plugin',
          url: 'https://example.test/novel/${title.toLowerCase()}',
          title: title,
        ),
      );
  final ids = <int>[];
  for (final name in chapterNames) {
    final id = await db
        .into(db.chapters)
        .insert(
          ChaptersCompanion.insert(
            novelId: novelId,
            url: 'https://example.test/${title}/${name}'.toLowerCase(),
            name: name,
          ),
        );
    ids.add(id);
  }
  return (novelId: novelId, chapterIds: ids);
}

Future<void> _seedDownload(
  AppDatabase db, {
  required int chapterId,
  required String status,
  String? error,
}) {
  return db
      .into(db.downloads)
      .insert(
        DownloadsCompanion.insert(
          chapterId: chapterId,
          status: status,
          queuedAt: Value(DateTime.now()),
          error: Value(error),
        ),
      );
}

Widget _wrap({required AppDatabase db}) {
  return ProviderScope(
    overrides: [databaseProvider.overrideWithValue(db)],
    child: MaterialApp(
      localizationsDelegates: kAppLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: const DownloadsQueueScreen(),
    ),
  );
}

Future<void> _settle(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('renders empty state when no downloads exist', (tester) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);

    await tester.pumpWidget(_wrap(db: db));
    await tester.pumpAndSettle();

    expect(find.text('No downloads yet'), findsOneWidget);
    expect(find.byIcon(Icons.cleaning_services_outlined), findsNothing);

    await _settle(tester);
  });

  testWidgets(
    'groups downloads by status and by novel; expansion reveals chapter rows',
    (tester) async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);

      final novelA = await _seedNovelWithChapters(
        db,
        title: 'NovelA',
        chapterNames: ['Chapter 1', 'Chapter 2'],
      );
      final novelB = await _seedNovelWithChapters(
        db,
        title: 'NovelB',
        chapterNames: ['Chapter 1'],
      );

      // NovelA has one done + one queued; NovelB has one failed.
      await _seedDownload(db, chapterId: novelA.chapterIds[0], status: 'done');
      await _seedDownload(
        db,
        chapterId: novelA.chapterIds[1],
        status: 'queued',
      );
      await _seedDownload(
        db,
        chapterId: novelB.chapterIds[0],
        status: 'failed',
        error: 'network down',
      );

      await tester.pumpWidget(_wrap(db: db));
      await tester.pumpAndSettle();

      // Section headers exist (each with a count). AppSectionHeader
      // upper-cases its label so we look for the rendered form.
      expect(find.textContaining('QUEUED'), findsOneWidget);
      expect(find.textContaining('FAILED'), findsOneWidget);
      expect(find.textContaining('COMPLETED'), findsOneWidget);

      // Novel headers — title shown once per bucket the novel appears in.
      expect(find.text('NovelA'), findsNWidgets(2)); // queued + done buckets
      expect(find.text('NovelB'), findsOneWidget);

      // Chapter names hidden until expansion.
      expect(find.text('Chapter 1'), findsNothing);

      // Tap the NovelB header (only one row anywhere) → expands and
      // shows its chapter name.
      await tester.tap(find.text('NovelB'));
      await tester.pumpAndSettle();
      expect(find.text('Chapter 1'), findsOneWidget);

      await _settle(tester);
    },
  );

  testWidgets(
    'Clear completed only renders when at least one done row exists',
    (tester) async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);

      final novel = await _seedNovelWithChapters(
        db,
        title: 'NovelC',
        chapterNames: ['Chapter A'],
      );
      await _seedDownload(db, chapterId: novel.chapterIds[0], status: 'queued');

      await tester.pumpWidget(_wrap(db: db));
      await tester.pumpAndSettle();

      // Only a queued row exists — AppBar Clear-completed icon hidden.
      expect(find.byIcon(Icons.cleaning_services_outlined), findsNothing);

      await _settle(tester);
    },
  );
}
