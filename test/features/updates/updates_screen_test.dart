// Phase 4.6 tests — UpdatesScreen.
//
// Asserts:
//   - Empty state shows when no library novels have unread chapters.
//   - Rows render for unread chapters from library novels (ordered desc
//     by dateUpload).
//   - Chapters from non-library novels are excluded.
//   - Read chapters are excluded.

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:novel/core/database/database.dart';
import 'package:novel/core/database/database_provider.dart';
import 'package:novel/features/updates/data/updates_providers.dart';
import 'package:novel/features/updates/ui/updates_screen.dart';
import 'package:novel/l10n/generated/app_localizations.dart';

Future<int> _seedNovel(
  AppDatabase db, {
  required String title,
  required bool inLibrary,
}) {
  return db
      .into(db.novels)
      .insert(
        NovelsCompanion.insert(
          sourceId: 'test_plugin',
          url: 'https://example.test/novel/$title'.toLowerCase().replaceAll(
            ' ',
            '-',
          ),
          title: title,
          inLibrary: Value(inLibrary),
        ),
      );
}

Future<int> _seedChapter(
  AppDatabase db, {
  required int novelId,
  required String name,
  required String url,
  DateTime? dateUpload,
  bool isRead = false,
}) {
  return db
      .into(db.chapters)
      .insert(
        ChaptersCompanion.insert(
          novelId: novelId,
          url: url,
          name: name,
          dateUpload: Value(dateUpload),
          isRead: Value(isRead),
        ),
      );
}

Widget _wrap({required AppDatabase db}) {
  return ProviderScope(
    overrides: [databaseProvider.overrideWithValue(db)],
    child: MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: const UpdatesScreen(),
    ),
  );
}

Future<void> _settle(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'renders empty state when no library novels have unread chapters',
    (tester) async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);

      // Non-library novel with chapters — should be ignored.
      final outOfLibrary = await _seedNovel(
        db,
        title: 'Not Saved',
        inLibrary: false,
      );
      await _seedChapter(
        db,
        novelId: outOfLibrary,
        name: 'Ignored Chapter',
        url: 'https://example.test/ignored',
      );

      await tester.pumpWidget(_wrap(db: db));
      await tester.pumpAndSettle();

      expect(find.text('No new chapters'), findsOneWidget);
      expect(find.text('Ignored Chapter'), findsNothing);

      await _settle(tester);
    },
  );

  testWidgets(
    'lists unread chapters from library novels ordered by dateUpload desc',
    (tester) async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);

      final libNovel = await _seedNovel(
        db,
        title: 'Library Novel',
        inLibrary: true,
      );
      // Older chapter first to verify ordering swaps them in the UI.
      await _seedChapter(
        db,
        novelId: libNovel,
        name: 'Older Chapter',
        url: 'https://example.test/lib/ch-old',
        dateUpload: DateTime(2024, 1, 1),
      );
      await _seedChapter(
        db,
        novelId: libNovel,
        name: 'Newer Chapter',
        url: 'https://example.test/lib/ch-new',
        dateUpload: DateTime(2024, 6, 1),
      );
      // Already-read chapter — should be excluded.
      await _seedChapter(
        db,
        novelId: libNovel,
        name: 'Already Read',
        url: 'https://example.test/lib/ch-read',
        dateUpload: DateTime(2024, 3, 1),
        isRead: true,
      );

      // Non-library novel — should be excluded.
      final otherNovel = await _seedNovel(
        db,
        title: 'Browsed Only',
        inLibrary: false,
      );
      await _seedChapter(
        db,
        novelId: otherNovel,
        name: 'Out Of Library',
        url: 'https://example.test/other/ch',
        dateUpload: DateTime(2024, 7, 1),
      );

      await tester.pumpWidget(_wrap(db: db));
      await tester.pumpAndSettle();

      // Two unread library chapters, no others.
      expect(find.text('Newer Chapter'), findsOneWidget);
      expect(find.text('Older Chapter'), findsOneWidget);
      expect(find.text('Already Read'), findsNothing);
      expect(find.text('Out Of Library'), findsNothing);

      // Newer-Chapter row precedes Older-Chapter row in the list. The
      // y-coordinate of "Newer" should be smaller than "Older".
      final newerCenter = tester.getCenter(find.text('Newer Chapter'));
      final olderCenter = tester.getCenter(find.text('Older Chapter'));
      expect(newerCenter.dy, lessThan(olderCenter.dy));

      await _settle(tester);
    },
  );

  testWidgets(
    'AppBar subtitle defaults to never-refreshed copy on a fresh DB',
    (tester) async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);

      await tester.pumpWidget(_wrap(db: db));
      await tester.pumpAndSettle();

      expect(
        find.text('Pull down or tap refresh to check for updates'),
        findsOneWidget,
      );

      await _settle(tester);
    },
  );

  group('isChapterNew', () {
    test('returns false when there is no previous refresh watermark', () {
      final row = _mkRow(dateUpload: DateTime(2026, 5, 1));
      expect(isChapterNew(row, null), isFalse);
    });

    test('returns false when the chapter has no dateUpload', () {
      final row = _mkRow(dateUpload: null);
      expect(isChapterNew(row, DateTime(2026, 1, 1)), isFalse);
    });

    test('returns true when dateUpload is strictly after the watermark', () {
      final row = _mkRow(dateUpload: DateTime(2026, 5, 10));
      expect(isChapterNew(row, DateTime(2026, 5, 1)), isTrue);
    });

    test('returns false when dateUpload equals the watermark', () {
      final stamp = DateTime(2026, 5, 1);
      final row = _mkRow(dateUpload: stamp);
      expect(isChapterNew(row, stamp), isFalse);
    });

    test('returns false when dateUpload is before the watermark', () {
      final row = _mkRow(dateUpload: DateTime(2026, 4, 1));
      expect(isChapterNew(row, DateTime(2026, 5, 1)), isFalse);
    });
  });
}

UpdatesRow _mkRow({required DateTime? dateUpload}) {
  return (
    chapter: ChapterEntity(
      id: 1,
      novelId: 1,
      url: 'https://example.test/ch',
      name: 'Test Chapter',
      dateUpload: dateUpload,
      isRead: false,
      isBookmarked: false,
      scrollPosition: 0,
    ),
    novel: const NovelEntity(
      id: 1,
      sourceId: 'test_plugin',
      url: 'https://example.test/n',
      title: 'Test Novel',
      inLibrary: true,
      unreadCount: 0,
      isManga: false,
    ),
  );
}
