// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Riverpod providers for the plugin-repository system.
//
//   pluginRepoServiceProvider  — FutureProvider; depends on `dioProvider`
//                                (async) and `pluginInstallerProvider`.
//   pluginReposStreamProvider  — StreamProvider over the `plugin_repos`
//                                Drift table.
//   availablePluginsProvider   — FutureProvider; re-fetches all enabled
//                                repos' manifests when the repos
//                                stream emits a new value (so adding
//                                or removing a repo refreshes the
//                                Available list automatically).

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/database.dart';
import '../../../core/database/database_provider.dart';
import '../../../core/network/network_providers.dart';
import '../../../core/plugins/plugin_providers.dart';
import 'plugin_repo_service.dart';

final pluginRepoServiceProvider = FutureProvider<PluginRepoService>((
  ref,
) async {
  final db = ref.watch(databaseProvider);
  final dio = await ref.watch(dioProvider.future);
  final installer = ref.watch(pluginInstallerProvider);
  return PluginRepoService(db: db, dio: dio, installer: installer);
});

final pluginReposStreamProvider = StreamProvider<List<PluginRepoEntity>>((
  ref,
) async* {
  final service = await ref.watch(pluginRepoServiceProvider.future);
  yield* service.watchRepos();
});

final availablePluginsProvider = FutureProvider<List<AvailablePlugin>>((
  ref,
) async {
  // Re-emits when the underlying repos stream changes (add / remove
  // repo, or `lastSyncedAt` bumps from Sync-now).
  ref.watch(pluginReposStreamProvider);
  final service = await ref.watch(pluginRepoServiceProvider.future);
  return service.listAvailable();
});
