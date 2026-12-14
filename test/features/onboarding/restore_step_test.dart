// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// First-run setup: "Restore a backup".
//
// The first thing a returning user does, on an empty library — so unlike
// Settings → Backup it restores without a confirm dialog (there is nothing
// to overwrite, and a warning about nothing would only teach people to tap
// through warnings). These pin the flow through the file picker: one file
// picked and restored, a cancel that does nothing, and an unreadable file
// that is reported rather than swallowed.

import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:novel/widgets/app_sheet/app_sheets.dart';
import 'package:material_ui/material_ui.dart';

import 'package:novel/core/database/database.dart';
import 'package:novel/core/database/database_provider.dart';
import 'package:novel/features/backup/data/backup_service.dart';
import 'package:novel/features/onboarding/ui/steps/restore_step.dart';
import 'package:novel/l10n/app_localizations_delegates.dart';
import 'package:novel/l10n/generated/app_localizations.dart';

import '../../support/fake_file_picker.dart';
import '../../support/real_async.dart';
import '../../support/sample_backup.dart';

final t = lookupAppLocalizations(const Locale('en'));

Future<void> pumpStep(WidgetTester tester, AppDatabase db) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [databaseProvider.overrideWithValue(db)],
      child: MaterialApp(
        localizationsDelegates: kAppLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: Builder(builder: const RestoreStep().build)),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<int> novelCount(AppDatabase db) async =>
    (await db.select(db.novels).get()).length;

void main() {
  late List<int> sample;
  setUpAll(() async => sample = await sampleBackupBytes());

  late AppDatabase db;
  late FakeFilePicker picker;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    picker = installFakeFilePicker();
  });
  tearDown(() => db.close());

  testWidgets('restores the picked backup straight away', (tester) async {
    picker.file = FakePlatformFile('mine.$kBackupExtension', sample);
    await pumpStep(tester, db);

    await tester.tap(find.text(t.onboardingRestoreFromBackup));
    // Decoded on another isolate; the tile's spinner runs until the
    // missing-sources dialog is closed.
    await pumpUntilFound(tester, find.text(t.backupMissingPluginsTitle));
    expect(find.text(t.backupMissingPluginsTitle), findsOneWidget);

    expect(picker.opened, ['pickFile']);
    expect(picker.lastDialogTitle, t.backupRestoreTitle);
    expect(
      find.text(t.backupRestoreConfirmTitle),
      findsNothing,
      reason: 'an empty library has nothing to confirm overwriting',
    );
    expect(await novelCount(db), kSampleBackupNovels);

    // The notice slides up; let it arrive before tapping it.
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.widgetWithText(AppSheetButtonCard, t.commonOk));
    await tester.pumpAndSettle();

    // The tile now says what came back, and the one thing a backup
    // cannot bring back is named right where the user will be asked.
    expect(
      find.text(
        t.backupRestoreDone(kSampleBackupNovels, kSampleBackupChapters),
      ),
      findsOneWidget,
    );
    expect(find.text(t.onboardingRestoreStorageNote), findsOneWidget);
  });

  testWidgets('cancelling the picker restores nothing', (tester) async {
    picker.file = null; // the user closed the dialog
    await pumpStep(tester, db);

    await tester.tap(find.text(t.onboardingRestoreFromBackup));
    await settleWithRealWork(tester);

    expect(picker.opened, ['pickFile']);
    expect(await novelCount(db), 0);
    expect(find.text(t.backupRestoreFailed), findsNothing);
    expect(find.text(t.onboardingRestoreFromBackupSubtitle), findsOneWidget);
    expect(find.text(t.onboardingRestoreStorageNote), findsNothing);
  });

  testWidgets('an unreadable file is reported, not swallowed', (tester) async {
    picker.file = FakePlatformFile.unreadable(
      'gone.$kBackupExtension',
      const FileSystemException('No such file'),
    );
    await pumpStep(tester, db);

    await tester.tap(find.text(t.onboardingRestoreFromBackup));
    await settleWithRealWork(tester);

    expect(find.text(t.backupRestoreFailed), findsOneWidget);
    expect(await novelCount(db), 0);
    expect(find.text(t.onboardingRestoreFromBackupSubtitle), findsOneWidget);
  });
}
