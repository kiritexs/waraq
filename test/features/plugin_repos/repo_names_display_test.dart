// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// A repository's name follows the app's language on screen.
//
// Hibr names itself "Hibr" with an Arabic translation. The Arabic UI shows
// the Arabic name, the English UI the default one — after each plugin in
// Browse › Extensions › Available, and on the repositories list.

import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:novel/core/database/database.dart';
import 'package:novel/core/theme/app_theme.dart';
import 'package:novel/core/database/database_provider.dart';
import 'package:novel/core/plugins/plugin_icon_storage_service.dart';
import 'package:novel/features/plugin_repos/data/plugin_repo_providers.dart';
import 'package:novel/features/plugin_repos/data/plugin_repo_service.dart';
import 'package:novel/features/plugin_repos/data/repo_names.dart';
import 'package:novel/features/plugin_repos/ui/available_plugins_section.dart';
import 'package:novel/features/plugin_repos/ui/plugin_repos_section.dart';
import 'package:novel/l10n/app_localizations_delegates.dart';
import 'package:novel/l10n/generated/app_localizations.dart';

const _hibrAr = 'حبر'; // حبر
const _url = 'https://example.test/hibr/index.min.json';

final _available = AvailablePlugin(
  entry: const RepoManifestEntry(
    id: 'royalroad',
    name: 'Royal Road',
    version: '1.0.0',
    language: 'en',
    codeUrl: 'plugins/royalroad.js',
    checksum: 'abc',
  ),
  repoId: 1,
  repoUrl: _url,
  repoName: 'Hibr',
  repoNames: const {'ar': _hibrAr},
);

final _repo = PluginRepoEntity(
  id: 1,
  url: _url,
  enabled: true,
  name: 'Hibr',
  localizedNames: encodeRepoNames(const {'ar': _hibrAr}),
);

void main() {
  late AppDatabase db;
  setUp(() => db = AppDatabase.forTesting(NativeDatabase.memory()));
  tearDown(() => db.close());

  Future<void> pump(WidgetTester tester, Locale locale, Widget child) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          availablePluginsProvider.overrideWith((_) async => [_available]),
          pluginReposStreamProvider.overrideWith((_) => Stream.value([_repo])),
          // No icons stored and none to fetch: the glyph, no disk.
          pluginIconStorageProvider.overrideWith(
            (_) => Completer<PluginIconStorageService>().future,
          ),
        ],
        child: MaterialApp(
          theme: buildLightTheme(),
          locale: locale,
          localizationsDelegates: kAppLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(body: SingleChildScrollView(child: child)),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  group('after each available plugin', () {
    testWidgets('the Arabic UI shows the Arabic name', (tester) async {
      await pump(tester, const Locale('ar'), const AvailablePluginsSection());
      expect(find.text('v1.0.0 · en · $_hibrAr'), findsOneWidget);
    });

    testWidgets('the English UI shows the default name', (tester) async {
      await pump(tester, const Locale('en'), const AvailablePluginsSection());
      expect(find.text('v1.0.0 · en · Hibr'), findsOneWidget);
    });
  });

  group('on the repositories list', () {
    testWidgets('the Arabic UI shows the Arabic name', (tester) async {
      await pump(tester, const Locale('ar'), const PluginReposSection());
      expect(find.text(_hibrAr), findsOneWidget);
      expect(find.text('Hibr'), findsNothing);
    });

    testWidgets('the English UI shows the default name', (tester) async {
      await pump(tester, const Locale('en'), const PluginReposSection());
      expect(find.text('Hibr'), findsOneWidget);
      expect(find.text(_hibrAr), findsNothing);
    });
  });

  group('at large text', () {
    testWidgets('Install is an icon with a label, and the details stay', (
      tester,
    ) async {
      await pump(
        tester,
        const Locale('en'),
        Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(2)),
            child: const AvailablePluginsSection(),
          ),
        ),
      );
      // A labelled button took half the row at 2x and cut the details.
      expect(find.widgetWithText(FilledButton, 'Install'), findsNothing);
      expect(find.byTooltip('Install'), findsOneWidget);
      // White on indigo, not the theme's grey for plain icon buttons.
      final glyph = tester.element(find.byIcon(Icons.download_outlined));
      expect(IconTheme.of(glyph).color, Theme.of(glyph).colorScheme.onPrimary);
      expect(find.text('v1.0.0 · en · Hibr'), findsOneWidget);
    });
  });
}
