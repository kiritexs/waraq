// Riverpod providers for the plugin layer.
//
//   pluginInstallerProvider → install / uninstall / enable / disable / watch
//   pluginServiceProvider   → invoke plugin methods (Future-typed because
//                             it depends on dioProvider which is async)

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../database/database_provider.dart';
import '../network/network_providers.dart';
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
