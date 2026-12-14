// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Riverpod providers for the plugin layer.
//
//   pluginInstallerProvider → install / uninstall / enable / disable / watch
//   pluginServiceProvider   → invoke plugin methods (Future-typed because
//                             it depends on dioProvider which is async)

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../database/database_provider.dart';
import '../network/network_providers.dart';
import 'plugin_filters_schema.dart';
import 'plugin_installer.dart';
import 'plugin_service.dart';
import 'plugin_settings_service.dart';

final pluginInstallerProvider = Provider<PluginInstaller>((ref) {
  final db = ref.watch(databaseProvider);
  return PluginInstaller(db);
});

final pluginServiceProvider = FutureProvider<PluginService>((ref) async {
  final db = ref.watch(databaseProvider);
  final dio = await ref.watch(dioProvider.future);
  final settingsService = ref.watch(pluginSettingsServiceProvider);
  return PluginService(db: db, dio: dio, settingsService: settingsService);
});

/// The declared search-filter schema for a source (empty when it declares
/// none). Drives the Source Detail "Filter" tab. autoDispose — only the
/// open source needs it.
final pluginFiltersProvider = FutureProvider.autoDispose
    .family<List<FilterSchema>, String>((ref, pluginId) async {
      final service = await ref.watch(pluginServiceProvider.future);
      return service.getFilters(pluginId);
    });
