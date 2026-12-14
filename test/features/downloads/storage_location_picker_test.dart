// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Choosing a download folder has to work on desktop, from anywhere.
//
// It did not. The desktop branch of `StorageLocationService.pick()` called
// a nullable `localDirectoryPicker` field that NOTHING assigned except one
// screen — Settings → Downloads — at the moment it was used. Everywhere
// else the field was null, `pick()` returned null, and every caller reads
// null as "the user cancelled".
//
// So on Windows / Linux / macOS the FIRST-RUN storage step showed a
// "Choose folder" button that did nothing at all, forever, with no error.
// And because the service is a plain `Provider` and therefore shared, the
// behaviour depended on history: visit Settings first and onboarding
// started working, because that screen had left its picker behind on the
// shared instance.
//
// These tests pin the fix by driving the service the way onboarding does —
// with NOTHING injected — so a regression to a screen-assigned picker
// fails here rather than on a user's first launch.

import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:novel/core/database/database.dart';
import 'package:novel/core/settings/app_settings_service.dart';
import 'package:novel/features/downloads/data/storage_location_service.dart';

import '../../support/fake_file_picker.dart';

void main() {
  late AppDatabase db;
  late StorageLocationService service;
  late FakeFilePicker picker;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    service = StorageLocationService(AppSettingsService(db));
    picker = installFakeFilePicker();
    // Widget tests report android; this is about the DESKTOP branch.
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
  });
  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    return db.close();
  });

  test('a fresh service opens the real dialog — no screen wiring', () async {
    // The regression in one line: this service has had nothing injected,
    // exactly as during first-run setup.
    picker.directory = r'D:\Books\Waraq';

    final chosen = await service.pick(dialogTitle: 'Choose where files go');

    expect(picker.opened, [
      'getDirectoryPath',
    ], reason: 'pick() never reached a dialog — the button does nothing');
    // file_picker answers a directory URI, which ends in a separator;
    // the stored root must stay the plain path it has always been, or
    // re-picking the same folder would store a different string.
    expect(chosen, r'D:\Books\Waraq');
    expect(
      await service.savedRoot(),
      r'D:\Books\Waraq',
      reason: 'the choice was not persisted as a plain path',
    );
  });

  test('a Linux folder keeps its path style too', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    picker.directory = '/home/reader/Waraq';

    expect(await service.pick(), '/home/reader/Waraq');
    expect(await service.savedRoot(), '/home/reader/Waraq');
  });

  test('and the caller\'s dialog title reaches it', () async {
    picker.directory = r'C:\Waraq';

    await service.pick(dialogTitle: 'Choose where files go');

    expect(picker.lastDialogTitle, 'Choose where files go');
  });

  test('cancelling leaves the saved root alone', () async {
    // null from the dialog means the user backed out — it must NOT be
    // confused with the old "no picker was wired up" null, and must not
    // clear a folder that was already chosen.
    await service.setRoot(r'D:\Existing');
    picker.directory = null;

    expect(await service.pick(), isNull);
    expect(
      await service.savedRoot(),
      r'D:\Existing',
      reason: 'a cancelled pick discarded the folder the user already had',
    );
  });

  test('an injected picker still wins, for tests that need one', () async {
    picker.directory = r'D:\FromDialog';
    service.localDirectoryPicker = () async => r'D:\Injected';

    expect(await service.pick(), r'D:\Injected');
    expect(
      picker.opened,
      isEmpty,
      reason: 'the seam must short-circuit the real dialog',
    );
  });

  test('desktop offers the picker but does not require one', () async {
    // Desktop has a working default (`<Documents>/Waraq`), so the step
    // must never block — unlike Android, which has nowhere to write.
    expect(service.supportsPicker, isTrue);
    expect(service.requiresPicker, isFalse);
  });
}
