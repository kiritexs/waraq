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
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:novel/app.dart';
import 'package:novel/core/database/database.dart';
import 'package:novel/core/database/database_provider.dart';
import 'package:novel/core/settings/app_settings_service.dart';
import 'package:novel/features/onboarding/data/onboarding_service.dart';
import 'package:novel/features/onboarding/ui/onboarding_screen.dart';

void main() {
  late AppDatabase db;

  setUp(() => db = AppDatabase.forTesting(NativeDatabase.memory()));
  tearDown(() => db.close());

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
    await tester.pumpAndSettle();
  }

  Future<void> unmount(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
  }

  /// Walks to the end and finishes.
  ///
  /// Widget tests report `defaultTargetPlatform` as android, so this
  /// exercises the ANDROID path — including the storage step actually
  /// blocking, which is why the deferral is tapped here rather than
  /// three plain Nexts.
  Future<void> completeFlow(WidgetTester tester) async {
    await tester.tap(find.text('Next')); // language -> theme
    await tester.pumpAndSettle();
    await tester.tap(find.text('Next')); // theme -> storage
    await tester.pumpAndSettle();
    await tester.tap(find.text('Set this up later'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Next')); // storage -> sources
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start reading'));
    await tester.pumpAndSettle();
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

  testWidgets('the storage step blocks until it is answered', (tester) async {
    // The other half of the same contract: it should not be possible to
    // walk PAST the folder step without noticing it, because downloads,
    // backups and local files all fail silently without a grant.
    await pumpApp(tester);
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('Choose where files go'), findsOneWidget);

    // Next is present but inert.
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(
      find.text('Choose where files go'),
      findsOneWidget,
      reason: 'still on storage — the button must not have advanced',
    );

    await tester.tap(find.text('Set this up later'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('Add a source'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('deferring the folder says what stays broken', (tester) async {
    // Skipping must not read as free.
    await pumpApp(tester);
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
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
    await pumpApp(tester);
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('Pick a look'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(find.text('Choose your language'), findsOneWidget);
    // And a further back on step one does NOT close the app — setup is
    // the whole app at that point, so there is nowhere to go.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(OnboardingScreen), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('choices made during setup are kept', (tester) async {
    await pumpApp(tester);

    await tester.tap(find.text('العربية'));
    await tester.pumpAndSettle();

    final settings = AppSettingsService(db);
    expect((await settings.getLocale())?.languageCode, 'ar');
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
