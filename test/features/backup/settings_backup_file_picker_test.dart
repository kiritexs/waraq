// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Settings → Backup: export to and restore from a file the user picks.
//
// These are the two buttons that move a user's library in or out of the
// app, and the export one has lied before: on file_picker 8.3.7 desktop
// `saveFile` dropped the bytes, and this screen said "Backup saved" over a
// file that did not exist. The user found out after a reinstall.
//
// So the export tests use the real file system — a temp folder stands in
// for the place the user chose — and check what the user is TOLD against
// what is actually on disk.

import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:novel/widgets/app_sheet/app_sheets.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import 'package:novel/core/database/database.dart';
import 'package:novel/core/database/database_provider.dart';
import 'package:novel/core/settings/app_settings_service.dart';
import 'package:novel/features/backup/data/auto_backup_service.dart';
import 'package:novel/features/backup/data/backup_service.dart';
import 'package:novel/features/backup/ui/settings_backup_screen.dart';
import 'package:novel/l10n/app_localizations_delegates.dart';
import 'package:novel/l10n/generated/app_localizations.dart';

import '../../support/fake_chapter_store.dart';
import '../../support/fake_file_picker.dart';
import '../../support/real_async.dart';
import '../../support/sample_backup.dart';

final t = lookupAppLocalizations(const Locale('en'));

late List<int> sample;

Future<void> pumpScreen(WidgetTester tester, AppDatabase db) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        databaseProvider.overrideWithValue(db),
        // The automatic-backup section lists a folder on open; there is
        // none in a test.
        autoBackupServiceProvider.overrideWithValue(
          AutoBackupService(
            backup: BackupService(db),
            settings: AppSettingsService(db),
            storeProvider: () async => FakeChapterStore(),
          ),
        ),
      ],
      child: MaterialApp(
        localizationsDelegates: kAppLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const SettingsBackupScreen(),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<int> novelCount(AppDatabase db) async =>
    (await db.select(db.novels).get()).length;

void main() {
  setUpAll(() async => sample = await sampleBackupBytes());

  late AppDatabase db;
  late FakeFilePicker picker;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    picker = installFakeFilePicker();
  });
  tearDown(() => db.close());

  group('export', () {
    late Directory chosenFolder;

    setUp(() {
      chosenFolder = Directory.systemTemp.createTempSync('waraq_export_');
    });
    tearDown(() => chosenFolder.deleteSync(recursive: true));

    testWidgets('writes the backup where the user chose, then says so', (
      tester,
    ) async {
      // What every platform's file_picker does since 12.0: write the
      // bytes to the chosen place and answer its URI.
      picker.onSave = (name, bytes) async {
        final file = File(p.join(chosenFolder.path, name))
          ..writeAsBytesSync(bytes);
        return Uri.file(file.path);
      };
      await pumpScreen(tester, db);

      await tester.tap(find.text(t.backupExportAction));
      await settleWithRealWork(tester);

      expect(picker.opened, ['saveFile']);
      final written = chosenFolder.listSync().whereType<File>().toList();
      expect(written, hasLength(1));
      expect(p.extension(written.single.path), '.$kBackupExtension');
      expect(
        written.single.lengthSync(),
        greaterThan(0),
        reason: 'the picker was handed no bytes to write',
      );
      expect(find.text(t.backupExportDone), findsOneWidget);
    });

    testWidgets('a save that never reached disk is reported as a failure', (
      tester,
    ) async {
      // The 8.3.7 desktop bug: a path comes back, nothing was written.
      picker.onSave = (name, _) async =>
          Uri.file(p.join(chosenFolder.path, name));
      await pumpScreen(tester, db);

      await tester.tap(find.text(t.backupExportAction));
      await settleWithRealWork(tester);

      expect(
        find.text(t.backupExportDone),
        findsNothing,
        reason: '"Backup saved" over a file that does not exist',
      );
      expect(find.text(t.backupExportFailed), findsOneWidget);
      expect(
        chosenFolder.listSync(),
        isEmpty,
        reason: 'checking the save left an empty file where the user chose',
      );
    });

    testWidgets('a short write is a failure too, not "Backup saved"', (
      tester,
    ) async {
      picker.onSave = (name, bytes) async {
        final file = File(p.join(chosenFolder.path, name))
          ..writeAsBytesSync(bytes.sublist(0, bytes.length ~/ 2));
        return Uri.file(file.path);
      };
      await pumpScreen(tester, db);

      await tester.tap(find.text(t.backupExportAction));
      await settleWithRealWork(tester);

      expect(find.text(t.backupExportDone), findsNothing);
      expect(find.text(t.backupExportFailed), findsOneWidget);
    });

    testWidgets('cancelling the dialog says nothing and writes nothing', (
      tester,
    ) async {
      picker.onSave = null; // the user closed the dialog
      await pumpScreen(tester, db);

      await tester.tap(find.text(t.backupExportAction));
      await settleWithRealWork(tester);

      expect(picker.opened, ['saveFile']);
      expect(chosenFolder.listSync(), isEmpty);
      expect(find.text(t.backupExportDone), findsNothing);
      expect(find.text(t.backupExportFailed), findsNothing);
      expect(
        find.byType(LinearProgressIndicator),
        findsNothing,
        reason: 'the screen stayed busy after a cancel',
      );
    });
  });

  group('restore', () {
    testWidgets('the picked file is restored after the user confirms', (
      tester,
    ) async {
      picker.file = FakePlatformFile('mine.$kBackupExtension', sample);
      await pumpScreen(tester, db);

      await tester.tap(find.text(t.backupRestoreAction));
      await tester.pumpAndSettle();

      expect(picker.opened, ['pickFile']);
      expect(picker.lastDialogTitle, t.backupRestoreTitle);
      // Restore changes the library, so it asks first — and has not
      // touched anything yet.
      expect(find.text(t.backupRestoreConfirmTitle), findsOneWidget);
      expect(await novelCount(db), 0);

      // The sheet slides up; let it arrive before tapping it.
      await tester.pump(const Duration(milliseconds: 500));
      await tester.tap(
        find.widgetWithText(AppSheetActionRow, t.backupRestoreAction),
      );
      // The file is decoded on another isolate, and the screen's progress
      // bar keeps running behind the dialog that follows, so it never
      // settles: wait for that dialog instead.
      await pumpUntilFound(tester, find.text(t.backupMissingPluginsTitle));
      // The sample's source plugin is not installed here, and the user is
      // told which one to install.
      expect(find.text(t.backupMissingPluginsTitle), findsOneWidget);

      expect(await novelCount(db), kSampleBackupNovels);
      expect(
        find.text(
          t.backupRestoreDone(kSampleBackupNovels, kSampleBackupChapters),
        ),
        findsOneWidget,
      );
      await tester.pump(const Duration(milliseconds: 500));
      await tester.tap(find.widgetWithText(AppSheetButtonCard, t.commonOk));
      await tester.pumpAndSettle();
    });

    testWidgets('cancelling the picker changes nothing and asks nothing', (
      tester,
    ) async {
      picker.file = null; // the user closed the dialog
      await pumpScreen(tester, db);

      await tester.tap(find.text(t.backupRestoreAction));
      await tester.pumpAndSettle();

      expect(picker.opened, ['pickFile']);
      expect(find.text(t.backupRestoreConfirmTitle), findsNothing);
      expect(find.text(t.backupRestoreFailed), findsNothing);
      expect(await novelCount(db), 0);
      expect(find.byType(LinearProgressIndicator), findsNothing);
    });

    testWidgets('a file that cannot be read is reported, not restored', (
      tester,
    ) async {
      picker.file = FakePlatformFile.unreadable(
        'gone.$kBackupExtension',
        const FileSystemException('No such file'),
      );
      await pumpScreen(tester, db);

      await tester.tap(find.text(t.backupRestoreAction));
      await tester.pumpAndSettle();

      expect(find.text(t.backupRestoreFailed), findsOneWidget);
      expect(
        find.text(t.backupRestoreConfirmTitle),
        findsNothing,
        reason: 'asked to confirm restoring a file it could not read',
      );
      expect(await novelCount(db), 0);
    });
  });
}
