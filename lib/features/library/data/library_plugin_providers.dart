// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Shared installed-plugins stream provider — pulled out so Library
// surfaces can consume it without taking a dependency on the Browse
// feature folder. Watches `PluginInstaller.watchAll()` which already
// re-emits on install / uninstall / enable-disable.

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/database.dart';
import '../../../core/plugins/plugin_providers.dart';

final installedPluginsProvider = StreamProvider<List<PluginEntity>>((ref) {
  final installer = ref.watch(pluginInstallerProvider);
  return installer.watchAll();
});
