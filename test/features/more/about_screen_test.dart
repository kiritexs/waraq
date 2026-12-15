// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Widget test for AboutScreen — Phase 5c.
//
// Asserts the identity block + detail rows render, that tapping the
// source-code row copies the URL, and that the debug-info row produces
// something a maintainer can actually triage from.
//
// The screen became a ConsumerWidget when debug info landed (it reads
// the plugin list), so it needs a real ProviderScope + database now.

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:novel/core/database/database.dart';
import 'package:novel/core/database/database_provider.dart';
import 'package:novel/features/more/ui/about_screen.dart';
import 'package:novel/l10n/app_localizations_delegates.dart';
import 'package:novel/l10n/generated/app_localizations.dart';

Widget _wrap(AppDatabase db) {
  return ProviderScope(
    overrides: [databaseProvider.overrideWithValue(db)],
    child: MaterialApp(
      localizationsDelegates: kAppLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: const AboutScreen(),
    ),
  );
}

AppDatabase _db() {
  final db = AppDatabase.forTesting(NativeDatabase.memory());
  addTearDown(db.close);
  return db;
}

/// Captures Clipboard.setData without needing a real platform impl.
List<String> _captureClipboard() {
  final captured = <String>[];
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          final args = call.arguments as Map?;
          final text = args?['text'] as String?;
          if (text != null) captured.add(text);
        }
        return null;
      });
  addTearDown(
    () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null),
  );
  return captured;
}

void main() {
  testWidgets('Open-source licenses opens the license page', (tester) async {
    await tester.pumpWidget(_wrap(_db()));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Open-source licenses'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open-source licenses'));
    await tester.pumpAndSettle();
    expect(find.byType(LicensePage), findsOneWidget);
  });

  testWidgets('renders app identity + license + repo + copyright', (
    tester,
  ) async {
    await tester.pumpWidget(_wrap(_db()));
    await tester.pumpAndSettle();

    expect(find.text('Waraq'), findsOneWidget); // app name
    expect(find.text('v0.1.0'), findsOneWidget); // version chip
    expect(find.text('License'), findsOneWidget);
    expect(find.text('Waraq Source-Available License'), findsOneWidget);
    expect(find.text('Source code'), findsOneWidget);
    expect(find.text('https://github.com/kiritexs/waraq'), findsOneWidget);
    expect(find.text('Copyright'), findsOneWidget);
  });

  testWidgets('tapping the source-code row copies the URL to the clipboard', (
    tester,
  ) async {
    // Intercept Clipboard.setData calls so the test doesn't need a
    // real platform implementation.
    final captured = _captureClipboard();

    await tester.pumpWidget(_wrap(_db()));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('https://github.com/kiritexs/waraq'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('https://github.com/kiritexs/waraq'));
    await tester.pumpAndSettle();

    expect(captured, ['https://github.com/kiritexs/waraq']);
    expect(find.text('Link copied to clipboard'), findsOneWidget);
  });

  testWidgets('debug info lists the app version and installed sources', (
    tester,
  ) async {
    final captured = _captureClipboard();
    final db = _db();
    await db
        .into(db.plugins)
        .insert(
          PluginsCompanion.insert(
            id: 'src.one',
            name: 'Source One',
            language: 'en',
            version: '1.2.3',
            repoUrl: 'https://example.test/index.min.json',
            jsCode: 'module.exports = {}',
          ),
        );
    await db
        .into(db.plugins)
        .insert(
          PluginsCompanion.insert(
            id: 'src.two',
            name: 'Source Two',
            language: 'ar',
            version: '0.9.0',
            repoUrl: 'https://example.test/index.min.json',
            jsCode: 'module.exports = {}',
            enabled: const Value(false),
          ),
        );

    await tester.pumpWidget(_wrap(db));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Debug info'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Debug info'));
    await tester.pumpAndSettle();

    expect(captured, hasLength(1));
    final info = captured.single;
    // The whole point is triage, so assert the facts a maintainer needs
    // rather than an exact format.
    expect(info, contains('Waraq: 0.1.0'));
    expect(info, contains('Source One 1.2.3 [en]'));
    // A disabled source is flagged — "it doesn't work" is sometimes a
    // source the user turned off and forgot about.
    expect(info, contains('Source Two 0.9.0 [ar] (disabled)'));
    expect(find.text('Debug info copied'), findsOneWidget);
  });

  testWidgets('debug info carries nothing identifying', (tester) async {
    // This gets pasted into public issue trackers. Library contents,
    // URLs the user visited, and file paths must never be in it.
    final captured = _captureClipboard();
    final db = _db();
    await db
        .into(db.novels)
        .insert(
          NovelsCompanion.insert(
            sourceId: 'src',
            url: 'https://private.test/my-secret-novel',
            title: 'A Novel I Am Reading',
          ),
        );

    await tester.pumpWidget(_wrap(db));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Debug info'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Debug info'));
    await tester.pumpAndSettle();

    final info = captured.single;
    expect(info, isNot(contains('A Novel I Am Reading')));
    expect(info, isNot(contains('private.test')));
  });
}
