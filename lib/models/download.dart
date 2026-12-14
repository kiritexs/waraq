// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Download domain model — mirror of the `downloads` table.

import 'package:freezed_annotation/freezed_annotation.dart';

part 'download.freezed.dart';
part 'download.g.dart';

enum DownloadStatus { queued, downloading, done, failed, cancelled }

@freezed
abstract class Download with _$Download {
  const factory Download({
    required int id,
    required int chapterId,
    required DownloadStatus status,
    String? localPath,
    String? error,
    @Default(0) int attempts,
    DateTime? queuedAt,
    DateTime? completedAt,
  }) = _Download;

  factory Download.fromJson(Map<String, dynamic> json) =>
      _$DownloadFromJson(json);
}
