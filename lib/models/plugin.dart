// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Plugin domain model — mirror of the `plugins` table. Note that the
// `jsCode` field is included because runtime calls need it; we just don't
// serialise it into backups (see Backup model).

import 'package:freezed_annotation/freezed_annotation.dart';

part 'plugin.freezed.dart';
part 'plugin.g.dart';

@freezed
abstract class Plugin with _$Plugin {
  const factory Plugin({
    required String id,
    required String name,
    required String language,
    required String version,
    required String repoUrl,
    required String jsCode,
    String? iconPath,
    @Default(false) bool isNsfw,
    DateTime? installedAt,
    @Default(true) bool enabled,
  }) = _Plugin;

  factory Plugin.fromJson(Map<String, dynamic> json) => _$PluginFromJson(json);
}
