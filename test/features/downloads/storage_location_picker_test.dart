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
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:novel/core/database/database.dart';
import 'package:novel/core/settings/app_settings_service.dart';
import 'package:novel/features/downloads/data/storage_location_service.dart';

/// Stands in for the native directory dialog.
///
/// `extends`, not `implements`: `FilePicker` is a `PlatformInterface` and
/// asserts on its private token, so an `implements` fake is rejected at
/// assignment. Extending also means new upstream methods keep their
/// default bodies instead of breaking this file.
class _FakeFilePicker extends FilePicker {
  _FakeFilePicker(this.answer);

  /// What the "dialog" returns; null models the user cancelling.
  final String? answer;
  int calls = 0;
  String? lastTitle;

  @override
  Future<String?> getDirectoryPath({
    String? dialogTitle,
    bool lockParentWindow = false,
    String? initialDirectory,
  }) async {
    calls++;
    lastTitle = dialogTitle;
    return answer;
  }
}

void main() {
  late AppDatabase db;
  late StorageLocationService service;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    service = StorageLocationService(AppSettingsService(db));
    // Widget tests report android; this is about the DESKTOP branch.
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
  });
  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    // Deliberately NOT restoring the previous instance: reading
    // `FilePicker.platform` throws until the plugin registers, which it
    // never does in a unit test. Each test installs its own fake, and
    // test files run in their own isolate, so nothing leaks out.
    return db.close();
  });

  test('a fresh service opens the real dialog — no screen wiring', () async {
    // The regression in one line: this service has had nothing injected,
    // exactly as during first-run setup.
    final picker = _FakeFilePicker(r'D:\Books\Waraq');
    FilePicker.platform = picker;

    final chosen = await service.pick(dialogTitle: 'Choose where files go');

    expect(
      picker.calls,
      1,
      reason: 'pick() never reached a dialog — the button does nothing',
    );
    expect(chosen, r'D:\Books\Waraq');
    expect(
      await service.savedRoot(),
      r'D:\Books\Waraq',
      reason: 'the choice was not persisted',
    );
  });

  test('and the caller\'s dialog title reaches it', () async {
    final picker = _FakeFilePicker(r'C:\Waraq');
    FilePicker.platform = picker;

    await service.pick(dialogTitle: 'Choose where files go');

    expect(picker.lastTitle, 'Choose where files go');
  });

  test('cancelling leaves the saved root alone', () async {
    // null from the dialog means the user backed out — it must NOT be
    // confused with the old "no picker was wired up" null, and must not
    // clear a folder that was already chosen.
    await service.setRoot(r'D:\Existing');
    FilePicker.platform = _FakeFilePicker(null);

    expect(await service.pick(), isNull);
    expect(
      await service.savedRoot(),
      r'D:\Existing',
      reason: 'a cancelled pick discarded the folder the user already had',
    );
  });

  test('an injected picker still wins, for tests that need one', () async {
    final picker = _FakeFilePicker(r'D:\FromDialog');
    FilePicker.platform = picker;
    service.localDirectoryPicker = () async => r'D:\Injected';

    expect(await service.pick(), r'D:\Injected');
    expect(
      picker.calls,
      0,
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
