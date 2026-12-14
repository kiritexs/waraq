// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// The "Update available" list on Browse › Extensions.
//
// This provider decides what the user is told they must act on. The
// failure modes are both silent: miss an update and the badge never
// appears (the user keeps using a broken extension), or list a plugin
// that is already current and the section never empties, which turns
// the header into permanent noise.

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:novel/core/database/database.dart';
import 'package:novel/core/database/database_provider.dart';
import 'package:novel/features/plugin_repos/data/plugin_repo_providers.dart';
import 'package:novel/features/plugin_repos/data/plugin_repo_service.dart';
import 'package:novel/features/plugin_repos/ui/available_plugins_section.dart';

AvailablePlugin _available(String id, String version) => AvailablePlugin(
  entry: RepoManifestEntry(
    id: id,
    name: id,
    version: version,
    language: 'en',
    codeUrl: 'https://example.test/$id.js',
    checksum: 'abc',
  ),
  repoId: 1,
  repoUrl: 'https://example.test/index.min.json',
  repoName: 'Test repo',
);

void main() {
  late AppDatabase db;

  setUp(() => db = AppDatabase.forTesting(NativeDatabase.memory()));
  tearDown(() => db.close());

  Future<void> installed(String id, String version) => db
      .into(db.plugins)
      .insert(
        PluginsCompanion.insert(
          id: id,
          name: id,
          language: 'en',
          version: version,
          jsCode: '// stub',
          repoUrl: 'https://example.test/index.min.json',
        ),
      );

  Future<List<AvailablePlugin>> pending(List<AvailablePlugin> available) async {
    final container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        availablePluginsProvider.overrideWith((_) async => available),
      ],
    );
    addTearDown(container.dispose);
    // Subscribe FIRST: the derived value reads two async sources, and a
    // bare `read` would start them and return the still-loading (empty)
    // answer — every case would trivially "pass".
    final sub = container.listen(pendingPluginUpdatesProvider, (_, _) {});
    addTearDown(sub.close);
    await container.read(availablePluginsProvider.future);
    await pumpEventQueue();
    return container.read(pendingPluginUpdatesProvider);
  }

  test('a newer manifest version is listed', () async {
    await installed('src', '1.0.0');
    final out = await pending([_available('src', '1.1.0')]);
    expect(out.map((p) => p.entry.id), ['src']);
  });

  test('an up-to-date plugin is not listed', () async {
    await installed('src', '1.1.0');
    expect(await pending([_available('src', '1.1.0')]), isEmpty);
  });

  test('an older manifest than what is installed is not listed', () async {
    // A repo that rolled back must not be offered as an "update" —
    // the user would be downgrading without being told.
    await installed('src', '2.0.0');
    expect(await pending([_available('src', '1.0.0')]), isEmpty);
  });

  test('a plugin that is not installed is not an update', () async {
    // It belongs under Available, with an Install button.
    expect(await pending([_available('src', '1.0.0')]), isEmpty);
  });

  test('lists only the outdated ones out of several', () async {
    await installed('old', '1.0.0');
    await installed('current', '3.0.0');
    final out = await pending([
      _available('old', '1.2.0'),
      _available('current', '3.0.0'),
      _available('never-installed', '9.0.0'),
    ]);
    expect(out.map((p) => p.entry.id), ['old']);
  });
}
