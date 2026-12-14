// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// First-run setup.
//
// The properties worth pinning are the ones whose failure is either
// invisible or unrecoverable:
//
//   It must appear exactly once. Showing it twice means the completion
//   flag is not being read; never showing it means a first-time user
//   lands in an empty library with no folder and no sources and no idea
//   why nothing works.
//
//   It must never trap anyone. Every step except storage has a working
//   default, and even storage has an escape hatch — a first launch that
//   dead-ends is the worst bug this screen could have, because the user
//   cannot get past it to report it.

import 'package:drift/native.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:novel/app.dart';
import 'package:novel/core/database/database.dart';
import 'package:novel/core/database/database_provider.dart';
import 'package:novel/core/settings/app_settings_service.dart';
import 'package:novel/features/backup/data/backup_service.dart';
import 'package:novel/features/onboarding/data/onboarding_service.dart';
import 'package:novel/features/onboarding/ui/onboarding_screen.dart';

void main() {
  late AppDatabase db;

  setUp(() => db = AppDatabase.forTesting(NativeDatabase.memory()));
  tearDown(() => db.close());

  /// Bounded, for the frames the main shell keeps scheduling.
  ///
  /// Once setup finishes the real app renders, and several of its
  /// sections load indefinitely without a network. They only used to
  /// settle because `downloadServiceProvider` awaited the JS plugin
  /// engine, which never starts in a test, so the widgets depending on it
  /// never got as far as showing a spinner. That await is gone — it made
  /// every remove and cancel wait on JavaScript booting — so settling is
  /// no longer a property of the shell.
  Future<void> settleShell(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }
  }

  Future<void> pumpApp(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1200, 2700);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: const NovelApp(),
      ),
    );
    // Bounded: this renders setup on a first run, but the SHELL once
    // onboarding is already complete — and the shell never goes quiet.
    await settleShell(tester);
  }

  Future<void> unmount(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
  }

  /// Walks to the end and finishes.
  ///
  /// Step-count agnostic on purpose: the flow has already gained a step
  /// once, and a helper that taps Next a fixed number of times fails
  /// the next time it does — in a way that looks like the feature
  /// broke rather than like the test needs a number changed.
  ///
  /// Widget tests report `defaultTargetPlatform` as android, so this
  /// walks the ANDROID path, storage block included.
  Future<void> completeFlow(WidgetTester tester) async {
    for (var guard = 0; guard < 10; guard++) {
      if (find.text('Start reading').evaluate().isNotEmpty) break;
      // Storage is the one step that can refuse to advance.
      if (find.text('Set this up later').evaluate().isNotEmpty) {
        await tester.tap(find.text('Set this up later'));
        await tester.pumpAndSettle();
      }
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
    }
    expect(
      find.text('Start reading'),
      findsOneWidget,
      reason: 'the flow never reached its last step',
    );
    await tester.tap(find.text('Start reading'));
    // Lands on the real app, which does not settle — see [settleShell].
    await settleShell(tester);
  }

  /// Advances to the step with [heading], deferring storage on the way
  /// past. For tests that need a step BEYOND the folder gate — use
  /// [goToStorage] to arrive at the gate itself, un-skipped.
  Future<void> goToStep(WidgetTester tester, String heading) async {
    for (var guard = 0; guard < 8; guard++) {
      if (find.text(heading).evaluate().isNotEmpty) return;
      if (find.text('Set this up later').evaluate().isNotEmpty) {
        await tester.tap(find.text('Set this up later'));
        await tester.pumpAndSettle();
      }
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
    }
    fail('never reached "$heading"');
  }

  /// Advances to the storage step, wherever it sits in the flow.
  Future<void> goToStorage(WidgetTester tester) async {
    for (var guard = 0; guard < 6; guard++) {
      if (find.text('Choose where files go').evaluate().isNotEmpty) return;
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
    }
    fail('never reached the storage step');
  }

  testWidgets('a fresh install opens on setup, not the library', (
    tester,
  ) async {
    await pumpApp(tester);
    expect(find.byType(OnboardingScreen), findsOneWidget);
    expect(find.text('Your library is empty'), findsNothing);
    await unmount(tester);
  });

  testWidgets('an app that has been set up skips it entirely', (tester) async {
    await OnboardingService(AppSettingsService(db)).markComplete();
    await pumpApp(tester);

    expect(find.byType(OnboardingScreen), findsNothing);
    expect(find.text('Your library is empty'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('setup can always be completed without choosing a folder', (
    tester,
  ) async {
    // The unrecoverable bug this screen could have is trapping someone
    // on step three. On Android the folder grant genuinely blocks, so
    // the escape hatch is the only thing standing between a broken
    // system picker and an app the user can never open.
    await pumpApp(tester);
    await completeFlow(tester);

    expect(find.byType(OnboardingScreen), findsNothing);
    expect(find.text('Your library is empty'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('a restore does not end the setup it is running inside', (
    tester,
  ) async {
    // Restore is step ONE, so it writes settings while the gate that
    // decides whether setup shows at all is still watching them. A
    // backup from a device that had finished setup carries
    // `onboarding_done = 'true'`, and that row landing tore the flow
    // down mid-way — skipping storage, which on Android is the folder
    // grant without which nothing can be written. The user reached the
    // library and had to find the setting themselves.
    await pumpApp(tester);
    expect(find.byType(OnboardingScreen), findsOneWidget);

    // Exactly what the restore step does, minus the file picker.
    await BackupService(db).restoreFromJson({
      'version': 1,
      'novels': <dynamic>[],
      'settings': {'onboarding_done': 'true', 'reader_font_size': '22'},
    });
    await tester.pumpAndSettle();

    expect(
      find.byType(OnboardingScreen),
      findsOneWidget,
      reason: 'the restore closed the setup flow around it',
    );
    // And the step that actually matters is still ahead of the user.
    await goToStorage(tester);
    expect(find.text('Choose where files go'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('the folder is asked right after the backup question', (
    tester,
  ) async {
    // Storage is the ONE answer a backup cannot carry, so it belongs
    // next to the restore step that just said so — not after language
    // and theme, which for a restoring user the restore has already set.
    await pumpApp(tester);
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();

    expect(
      find.text('Choose where files go'),
      findsOneWidget,
      reason: 'storage drifted away from the restore step it belongs beside',
    );
    await unmount(tester);
  });

  testWidgets('the storage step blocks until it is answered', (tester) async {
    // The other half of the same contract: it should not be possible to
    // walk PAST the folder step without noticing it, because downloads,
    // backups and local files all fail silently without a grant.
    await pumpApp(tester);
    await goToStorage(tester);

    // Next is present but inert.
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(
      find.text('Choose where files go'),
      findsOneWidget,
      reason: 'still on storage — the button must not have advanced',
    );
    // And it says why, rather than sitting there disabled.
    const hint = 'Choose a folder, or set it up later, to go on.';
    expect(find.text(hint), findsOneWidget);

    await tester.tap(find.text('Set this up later'));
    await tester.pumpAndSettle();
    expect(find.text(hint), findsNothing);
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    // Off storage. Which step follows is a layout decision the flow is
    // free to change; that it MOVED is the contract.
    expect(find.text('Choose where files go'), findsNothing);
    await unmount(tester);
  });

  testWidgets('deferring the folder says what stays broken', (tester) async {
    // Skipping must not read as free.
    await pumpApp(tester);
    await goToStorage(tester);
    await tester.tap(find.text('Set this up later'));
    await tester.pumpAndSettle();

    expect(
      find.textContaining('unavailable until you choose a folder'),
      findsOneWidget,
    );
    await unmount(tester);
  });

  testWidgets('finishing is remembered across a restart', (tester) async {
    await pumpApp(tester);
    await completeFlow(tester);
    await unmount(tester);

    // Same database, fresh widget tree — the flag has to have been
    // persisted, not merely held in memory.
    await pumpApp(tester);
    expect(find.byType(OnboardingScreen), findsNothing);
    await unmount(tester);
  });

  testWidgets('back walks the steps rather than leaving the app', (
    tester,
  ) async {
    // Which step is second is pinned by its own test above; this one
    // only cares that Back returns to whichever step came before.
    await pumpApp(tester);
    expect(find.text('Have you used Waraq before?'), findsOneWidget);
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('Choose where files go'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(
      find.text('Have you used Waraq before?'),
      findsOneWidget,
      reason: 'back did not return to the step before',
    );
    // And a further back on step one does NOT close the app — setup is
    // the whole app at that point, so there is nowhere to go.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(OnboardingScreen), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('choices made during setup are kept', (tester) async {
    await pumpApp(tester);
    // Walks to the language step wherever it sits, rather than counting
    // taps — the flow has been reordered twice now, and a fixed count
    // fails the next time in a way that reads as "the feature broke".
    await goToStep(tester, 'Choose your language');

    await tester.tap(find.text('العربية'));
    await tester.pumpAndSettle();

    final settings = AppSettingsService(db);
    expect((await settings.getLocale())?.languageCode, 'ar');
    await unmount(tester);
  });

  testWidgets('setup opens by asking about a backup', (tester) async {
    // Someone arriving with a backup should be offered it BEFORE they
    // hand-pick a theme, a language and a set of sources that the
    // restore would have set for them.
    await pumpApp(tester);
    expect(find.text('Have you used Waraq before?'), findsOneWidget);
    expect(find.text('Restore a backup'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('Back is absent on the first step', (tester) async {
    // There is nothing behind step one, and a dead control is worse
    // than no control.
    await pumpApp(tester);
    expect(find.text('Back'), findsNothing);

    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('Back'), findsOneWidget);
    await unmount(tester);
  });

  group('OnboardingService', () {
    test('defaults to incomplete', () async {
      final svc = OnboardingService(AppSettingsService(db));
      expect(await svc.isComplete(), isFalse);
    });

    test('markComplete persists, reset undoes it', () async {
      final svc = OnboardingService(AppSettingsService(db));
      await svc.markComplete();
      expect(await svc.isComplete(), isTrue);
      await svc.reset();
      expect(await svc.isComplete(), isFalse);
    });
  });
}
