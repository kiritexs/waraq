// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// The broken-plugin MaterialBanner: renders for a PluginException,
// Disable flips the plugin's enabled flag in the DB, and it no-ops when
// the error carries no recoverable plugin id.

import 'package:drift/native.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:novel/core/database/database.dart';
import 'package:novel/core/database/database_provider.dart';
import 'package:novel/core/plugins/plugin_installer.dart';
import 'package:novel/l10n/app_localizations_delegates.dart';
import 'package:novel/l10n/generated/app_localizations.dart';
import 'package:novel/widgets/plugin_error_toast.dart';

class _Harness extends StatelessWidget {
  const _Harness({required this.error});
  final Object error;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: ElevatedButton(
          onPressed: () => showPluginErrorToast(context, error),
          child: const Text('trigger'),
        ),
      ),
    );
  }
}

Future<void> _pump(WidgetTester tester, AppDatabase db, Object error) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [databaseProvider.overrideWithValue(db)],
      child: MaterialApp(
        localizationsDelegates: kAppLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: _Harness(error: error),
      ),
    ),
  );
  await tester.tap(find.text('trigger'));
  await tester.pumpAndSettle();
}

void main() {
  late AppDatabase db;
  late PluginInstaller installer;

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    installer = PluginInstaller(db);
    await installer.install(
      id: 'p1',
      name: 'Source One',
      language: 'en',
      version: '1.0.0',
      repoUrl: 'https://repo.test',
      jsCode: 'module.exports = {};',
    );
  });
  tearDown(() => db.close());

  testWidgets('a crash: a toast naming the source, Disable turns it off', (
    tester,
  ) async {
    await _pump(tester, db, 'PluginException(p1): TypeError: x is undefined');
    // A toast card, like every other message — not a pinned banner.
    expect(find.byType(MaterialBanner), findsNothing);
    expect(find.textContaining('Source One:'), findsOneWidget);
    expect(find.text('Disable source'), findsOneWidget);
    expect((await installer.get('p1'))!.enabled, isTrue, reason: 'not yet');

    await tester.tap(find.text('Disable source'));
    await tester.pumpAndSettle();
    expect((await installer.get('p1'))!.enabled, isFalse);
  });

  testWidgets('a message the source wrote: shown under its name, no Disable', (
    tester,
  ) async {
    // The source works and explains; calling it broken and offering to
    // disable it was the wrong advice.
    await _pump(
      tester,
      db,
      'PluginException(p1): Exception: p1: This novel moved — migrate it.',
    );
    expect(
      find.text('Source One: This novel moved — migrate it.'),
      findsOneWidget,
    );
    expect(find.text('Disable source'), findsNothing);
  });

  testWidgets('no-op when the error has no recoverable plugin id', (
    tester,
  ) async {
    await _pump(tester, db, Exception('no id here'));
    expect(find.textContaining('Source One'), findsNothing);
    expect(find.text('Disable source'), findsNothing);
  });
}
