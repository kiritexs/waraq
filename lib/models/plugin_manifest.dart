// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Plugin repository manifest — what `index.min.json` deserialises into.

import 'package:freezed_annotation/freezed_annotation.dart';

part 'plugin_manifest.freezed.dart';
part 'plugin_manifest.g.dart';

/// Top-level shape of `index.min.json`.
@freezed
abstract class PluginManifest with _$PluginManifest {
  const factory PluginManifest({
    @Default(1) int schema,
    required PluginRepoInfo repo,
    @Default(<PluginManifestEntry>[]) List<PluginManifestEntry> plugins,
  }) = _PluginManifest;

  factory PluginManifest.fromJson(Map<String, dynamic> json) =>
      _$PluginManifestFromJson(json);
}

/// Repo-level metadata.
@freezed
abstract class PluginRepoInfo with _$PluginRepoInfo {
  const factory PluginRepoInfo({
    required String name,
    required String url,
    String? maintainer,
  }) = _PluginRepoInfo;

  factory PluginRepoInfo.fromJson(Map<String, dynamic> json) =>
      _$PluginRepoInfoFromJson(json);
}

/// One plugin entry inside `index.min.json`.
@freezed
abstract class PluginManifestEntry with _$PluginManifestEntry {
  const factory PluginManifestEntry({
    required String id,
    required String name,
    required String version,
    required String language,
    @Default(false) bool nsfw,
    String? iconUrl,
    required String codeUrl,
    required String checksum,
    required String minAppVersion,
    String? description,
  }) = _PluginManifestEntry;

  factory PluginManifestEntry.fromJson(Map<String, dynamic> json) =>
      _$PluginManifestEntryFromJson(json);
}
