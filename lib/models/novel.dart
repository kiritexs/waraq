// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Novel domain model — mirror of the `novels` table but
// usable across UI and feature layers without leaking Drift types.

import 'package:freezed_annotation/freezed_annotation.dart';

part 'novel.freezed.dart';
part 'novel.g.dart';

enum NovelStatus { ongoing, completed, hiatus, unknown }

@freezed
abstract class Novel with _$Novel {
  const factory Novel({
    required int id,
    required String sourceId,
    required String url,
    required String title,
    String? author,
    String? coverUrl,
    String? description,
    String? language,
    @Default(NovelStatus.unknown) NovelStatus status,
    @Default(<String>[]) List<String> genres,
    @Default(false) bool inLibrary,
    DateTime? dateAdded,
    DateTime? lastUpdateCheck,
    @Default(0) int unreadCount,
    int? lastReadChapterId,
    @Default(false) bool isManga,
  }) = _Novel;

  factory Novel.fromJson(Map<String, dynamic> json) => _$NovelFromJson(json);
}
