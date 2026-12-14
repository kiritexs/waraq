// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Chapter domain model — mirror of the `chapters` table.

import 'package:freezed_annotation/freezed_annotation.dart';

part 'chapter.freezed.dart';
part 'chapter.g.dart';

@freezed
abstract class Chapter with _$Chapter {
  const factory Chapter({
    required int id,
    required int novelId,
    required String url,
    required String name,
    double? chapterNumber,
    DateTime? dateUpload,
    @Default(false) bool isRead,
    @Default(false) bool isBookmarked,

    /// Encoded as paragraph index + intra-paragraph fraction.
    @Default(0.0) double scrollPosition,

    DateTime? lastReadAt,
    int? sourceOrder,
  }) = _Chapter;

  factory Chapter.fromJson(Map<String, dynamic> json) =>
      _$ChapterFromJson(json);
}
