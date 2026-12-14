// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// The novel's title as the source now gives it, for a details refresh.
//
// The title used to be written once — when the row was first made from a
// listing card — and never again: a refresh updated author, synopsis,
// status, genres and cover, but kept the title. So a title saved while a
// plugin mis-decoded it (Novels Paradise 2.0.1 stored "An
// Extra&#8217;s POV") stayed broken after the plugin was fixed, and a
// source that renamed a novel was never followed.
//
// Shared by the details screen's refresh and the library update, so the
// two cannot disagree.

import 'package:drift/drift.dart' show Value;

/// The source's title for [details], or absent (keep the saved one) when
/// it sent none — a plugin that omits the title must not blank it.
Value<String> titleFromDetails(Map<String, dynamic> details) {
  final raw = details['title'];
  if (raw is! String) return const Value.absent();
  final title = raw.trim();
  return title.isEmpty ? const Value.absent() : Value(title);
}
