// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Backup payload — what gets written to `novel_backup_YYYY-MM-DD.zip`.
//
// Plugins are referenced by id + repo URL only (no `jsCode`). On restore
// the app re-fetches the plugin from its repo so we don't ship a stale
// copy of someone else's source.

import 'package:freezed_annotation/freezed_annotation.dart';

import 'chapter.dart';
import 'novel.dart';

part 'backup.freezed.dart';
part 'backup.g.dart';

@freezed
abstract class Backup with _$Backup {
  const factory Backup({
    @Default(1) int schemaVersion,
    required DateTime createdAt,
    required String appVersion,
    @Default(<Novel>[]) List<Novel> novels,
    @Default(<Chapter>[]) List<Chapter> chapters,
    @Default(<BackupPluginRef>[]) List<BackupPluginRef> plugins,
    @Default(<BackupCategory>[]) List<BackupCategory> categories,
    @Default(<String, String>{}) Map<String, String> settings,
  }) = _Backup;

  factory Backup.fromJson(Map<String, dynamic> json) => _$BackupFromJson(json);
}

/// Plugin reference inside a backup. Just enough to re-install on restore.
@freezed
abstract class BackupPluginRef with _$BackupPluginRef {
  const factory BackupPluginRef({
    required String id,
    required String repoUrl,
    required String version,
  }) = _BackupPluginRef;

  factory BackupPluginRef.fromJson(Map<String, dynamic> json) =>
      _$BackupPluginRefFromJson(json);
}

/// Category metadata inside a backup. We don't backup IDs because they
/// regenerate on restore.
@freezed
abstract class BackupCategory with _$BackupCategory {
  const factory BackupCategory({required String name, required int sortOrder}) =
      _BackupCategory;

  factory BackupCategory.fromJson(Map<String, dynamic> json) =>
      _$BackupCategoryFromJson(json);
}
