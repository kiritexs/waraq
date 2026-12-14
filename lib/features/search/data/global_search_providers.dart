// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Global search — the enabled-source list the `/search` screen fans
// `PluginService.search` out to. The per-source searches themselves run
// imperatively in the screen's State (results held there, not in a
// provider) so scrolling never re-runs them and result-bearing sources can
// be sorted to the top — see global_search_screen.dart.

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/database.dart';
import '../../../core/plugins/plugin_providers.dart';

/// Enabled installed sources to search across (sorted by language, name —
/// same order as the Sources tab).
final globalSearchSourcesProvider = StreamProvider<List<PluginEntity>>((ref) {
  return ref.watch(pluginInstallerProvider).watchAll(enabledOnly: true);
});
