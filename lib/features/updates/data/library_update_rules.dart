// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Which library novels an update checks, which it skips, and in what
// order — the decisions of Mihon's LibraryUpdateWorker, kept pure so every
// one of them is unit-tested without a database, a plugin or a clock.
//
// Mihon's order of business (verified against mihonapp/mihon main):
//
//   1. Targets: one category when the user refreshed a category tab (the
//      include/exclude scope is ignored then), otherwise every library
//      novel the scope allows.
//   2. Smart update: the first matching rule skips the novel — completed,
//      unread chapters, not started, not due yet.
//   3. Order: grouped by source, biggest group first, so the source with
//      the most work starts immediately instead of queueing behind small
//      ones; within a source by title.
//
// A request for explicit novels ("retry these") bypasses 1 and 2: the user
// named them.

import '../../../core/database/database.dart';
import '../../../core/settings/update_preferences.dart';
import '../../../core/utils/fetch_interval.dart';

/// What an update needs to know about one library novel.
class UpdateCandidate {
  const UpdateCandidate({
    required this.novel,
    required this.categoryIds,
    required this.totalChapters,
    required this.readChapters,
  });

  final NovelEntity novel;
  final Set<int> categoryIds;
  final int totalChapters;
  final int readChapters;

  int get unreadChapters => totalChapters - readChapters;
}

/// Why smart update left a novel alone.
enum SkipReason { completed, unread, notStarted, notDue }

/// The rule that skips [c], or null when it should be checked.
///
/// Checked in Mihon's order so the reason reported is the same one Mihon
/// would give for the same novel.
SkipReason? skipReasonFor(
  UpdateCandidate c,
  Set<SmartUpdateRule> rules,
  DateTime now,
) {
  if (rules.contains(SmartUpdateRule.skipCompleted) &&
      c.novel.status?.trim().toLowerCase() == 'completed') {
    return SkipReason.completed;
  }
  if (rules.contains(SmartUpdateRule.skipUnread) && c.unreadChapters > 0) {
    return SkipReason.unread;
  }
  if (rules.contains(SmartUpdateRule.skipNotStarted) &&
      c.totalChapters > 0 &&
      c.readChapters == 0) {
    return SkipReason.notStarted;
  }
  if (rules.contains(SmartUpdateRule.skipNotDue) &&
      !isDueForUpdate(c.novel.nextUpdate, now)) {
    return SkipReason.notDue;
  }
  return null;
}

/// What the user asked to update.
class LibraryUpdateRequest {
  /// The whole library, within the user's category scope.
  const LibraryUpdateRequest.library() : categoryId = null, novelIds = null;

  /// One library tab. [categoryId] may be [CategoryScope.uncategorized].
  const LibraryUpdateRequest.category(int this.categoryId) : novelIds = null;

  /// Exactly these novels — no scope, no smart update.
  const LibraryUpdateRequest.novels(Set<int> this.novelIds) : categoryId = null;

  final int? categoryId;
  final Set<int>? novelIds;

  bool get isExplicit => novelIds != null;
}

/// The novels [request] covers before smart update.
List<UpdateCandidate> selectTargets(
  Iterable<UpdateCandidate> library,
  LibraryUpdateRequest request,
  CategoryScope scope,
) {
  final ids = request.novelIds;
  if (ids != null) {
    return [
      for (final c in library)
        if (ids.contains(c.novel.id)) c,
    ];
  }
  final categoryId = request.categoryId;
  if (categoryId != null) {
    return [
      for (final c in library)
        if (_inCategory(c.categoryIds, categoryId)) c,
    ];
  }
  return [
    for (final c in library)
      if (scope.allows(c.categoryIds)) c,
  ];
}

bool _inCategory(Set<int> categoryIds, int categoryId) =>
    categoryId == CategoryScope.uncategorized
    ? categoryIds.isEmpty
    : categoryIds.contains(categoryId);

/// [targets] grouped per source for the sweep: biggest source first, each
/// source's novels by title. Each inner list runs sequentially — one
/// request at a time per site — and the groups run in parallel.
List<List<UpdateCandidate>> groupBySource(Iterable<UpdateCandidate> targets) {
  final bySource = <String, List<UpdateCandidate>>{};
  for (final c in targets) {
    bySource.putIfAbsent(c.novel.sourceId, () => []).add(c);
  }
  final groups = bySource.values.toList();
  for (final group in groups) {
    group.sort(
      (a, b) =>
          a.novel.title.toLowerCase().compareTo(b.novel.title.toLowerCase()),
    );
  }
  // Stable on ties so the order does not shuffle between runs.
  groups.sort((a, b) {
    final bySize = b.length.compareTo(a.length);
    return bySize != 0
        ? bySize
        : a.first.novel.sourceId.compareTo(b.first.novel.sourceId);
  });
  return groups;
}
