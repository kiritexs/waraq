// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// The update errors screen: grouped by what went wrong, worded by kind
// (never the exception's text), and a re-check of just those novels.

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:novel/core/database/database.dart';
import 'package:novel/core/database/database_provider.dart';
import 'package:novel/core/notifications/notification_routes.dart';
import 'package:novel/core/settings/app_settings_service.dart';
import 'package:novel/features/updates/data/library_update_controller.dart';
import 'package:novel/features/updates/data/update_error_log.dart';
import 'package:novel/features/updates/ui/update_errors_screen.dart';
import 'package:novel/l10n/app_localizations_delegates.dart';
import 'package:novel/l10n/generated/app_localizations.dart';

import '../../support/fake_library_update_controller.dart';

import '../../support/real_async.dart';

void main() {
  late AppDatabase db;
  late FakeLibraryUpdateController controller;

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    controller = FakeLibraryUpdateController();
    await db
        .into(db.plugins)
        .insert(
          PluginsCompanion.insert(
            id: 'kolnovel',
            name: 'Kol Novel',
            language: 'ar',
            version: '2.0.0',
            repoUrl: 'local',
            jsCode: '',
          ),
        );
  });
  tearDown(() => db.close());

  Future<void> pump(WidgetTester tester) async {
    final router = GoRouter(
      initialLocation: kUpdateErrorsRoute,
      routes: [
        GoRoute(
          path: '/updates',
          builder: (_, _) => const Scaffold(body: Text('updates screen')),
          routes: [
            GoRoute(
              path: 'errors',
              builder: (_, _) => const UpdateErrorsScreen(),
            ),
          ],
        ),
        GoRoute(
          path: '/novel/:id',
          builder: (_, s) => Text('novel ${s.pathParameters['id']}'),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          libraryUpdateControllerProvider.overrideWith(() => controller),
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

  Future<void> seedLog() => AppSettingsService(db).setUpdateErrorLog(
    UpdateErrorLog(
      at: DateTime(2026, 12, 10),
      failures: const [
        UpdateFailure(
          novelId: 1,
          novelTitle: 'Iron Vow',
          sourceId: 'kolnovel',
          kind: UpdateErrorKind.source,
          detail: 'chapter list moved',
        ),
        UpdateFailure(
          novelId: 2,
          novelTitle: 'Royal Tale',
          sourceId: 'royalroad',
          kind: UpdateErrorKind.cloudflareChallenge,
        ),
        UpdateFailure(
          novelId: 3,
          novelTitle: 'Offline One',
          sourceId: 'kolnovel',
          kind: UpdateErrorKind.connection,
        ),
      ],
    ),
  );

  testWidgets('opening the list counts as seeing it', (tester) async {
    // However the user got here — banner, notification, snackbar — the
    // Updates banner has said all it had to.
    await seedLog();
    await pump(tester);
    // The write starts on the test's fake clock: pump it through before
    // reading, or the read queues behind it forever.
    await settleWithRealWork(tester);
    final dismissed = await tester.runAsync(
      () => AppSettingsService(db).watchDismissedUpdateFailures().first,
    );
    expect(dismissed, {1, 2, 3});
    await unmount(tester);
  });

  testWidgets('no errors: says so', (tester) async {
    await pump(tester);
    expect(find.text('No errors'), findsOneWidget);
    expect(find.text('Check again'), findsNothing);
    await unmount(tester);
  });

  testWidgets('grouped by kind, worded by kind, with the source', (
    tester,
  ) async {
    await seedLog();
    await pump(tester);
    // Headings come from the KIND (upper-cased section labels).
    expect(find.text('NO INTERNET CONNECTION · 1'), findsOneWidget);
    expect(find.text('SOURCE ERROR · 1'), findsOneWidget);
    // A kind the user can act on says how; one they cannot does not.
    expect(find.textContaining('pass the check'), findsOneWidget);
    // The installed source shows by name; an unknown one by its id.
    expect(find.text('Kol Novel — chapter list moved'), findsOneWidget);
    expect(find.text('royalroad'), findsOneWidget);
    // Connection comes before the source's own error (actionable first).
    final connection = tester.getTopLeft(
      find.text('NO INTERNET CONNECTION · 1'),
    );
    final source = tester.getTopLeft(find.text('SOURCE ERROR · 1'));
    expect(connection.dy, lessThan(source.dy));
    await unmount(tester);
  });

  testWidgets('a row opens its novel', (tester) async {
    await seedLog();
    await pump(tester);
    await tester.tap(find.text('Iron Vow'));
    await tester.pumpAndSettle();
    expect(find.text('novel 1'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('Check again re-checks exactly these novels, then goes back', (
    tester,
  ) async {
    await seedLog();
    await pump(tester);
    await tester.tap(find.text('Check again'));
    await tester.pumpAndSettle();
    expect(controller.started, hasLength(1));
    expect(controller.started.single.novelIds, {1, 2, 3});
    expect(find.text('updates screen'), findsOneWidget);
    await unmount(tester);
  });
}
