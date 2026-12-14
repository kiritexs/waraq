// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// The image cache for plugin icons shown from the network.
//
// Icons come from repository manifests the USER added, so the hosts of
// those repositories are trusted — exempt from the private-address rule and
// nothing else, exactly as the icon download at install time
// (`plugin_icon_storage_service.dart`) and the code download already treat
// them. Without this a repository served from the user's own PC on their
// network (`plugin-server.mjs`) would list every plugin with a placeholder
// icon. Covers and chapter images use the content cache in
// `core/network/guarded_image_cache.dart`, which trusts nothing.

import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/database.dart';
import '../../../core/network/guarded_image_cache.dart';
import '../../../core/network/network_providers.dart';
import '../../../core/network/url_guard.dart';
import 'plugin_repo_providers.dart';

/// Cache key of [pluginIconImageCacheProvider] — also its folder name.
const String kPluginIconImageCacheKey = 'waraqPluginIcons';

/// The download step of [pluginIconImageCacheProvider], trusting the hosts
/// of the user's repositories as the list changes.
final pluginIconFileServiceProvider = Provider<GuardedImageFileService>((ref) {
  var trusted = const <String>{};
  ref.listen<AsyncValue<List<PluginRepoEntity>>>(pluginReposStreamProvider, (
    _,
    next,
  ) {
    final repos = next.valueOrNull;
    if (repos == null) return;
    trusted = {for (final repo in repos) ...trustedHostsFor(repo.url)};
  }, fireImmediately: true);
  return GuardedImageFileService(
    () => ref.read(dioProvider.future),
    trustedHosts: () => trusted,
  );
});

/// The cache for plugin icons. One instance for the app's lifetime.
final pluginIconImageCacheProvider = Provider<BaseCacheManager>(
  (ref) => CacheManager(
    Config(
      kPluginIconImageCacheKey,
      fileService: ref.watch(pluginIconFileServiceProvider),
    ),
  ),
);
