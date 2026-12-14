// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// "When is my library expecting its next chapters?"
//
// Reads the release-cadence estimate `LibraryRefreshService` writes onto
// each novel (see `fetch_interval.dart`) and turns it into a schedule.
//
// Scope decisions, both borrowed from Mihon's `GetUpcomingManga`:
//   * LIBRARY ONLY — a novel you merely browsed has no schedule worth
//     showing, and including them would bury the ones you follow.
//   * COMPLETED / CANCELLED NOVELS ARE EXCLUDED. A finished series has
//     no next chapter, so a predicted date for one is not just useless,
//     it's wrong in a way that makes the whole screen look broken.
//
// Novels with no estimate yet are omitted rather than shown as
// "unknown": the screen is a schedule, and a row with no date is noise.

import 'package:drift/drift.dart' hide Column;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/database.dart';
import '../../../core/database/database_provider.dart';

/// Novel statuses that mean "no further chapters are coming".
///
/// Matched case-insensitively against `novels.status`, which is whatever
/// free-form string the plugin reported — so this is a best-effort
/// filter over unnormalised source data, not a closed enum.
const Set<String> kFinishedStatuses = {
  'completed',
  'complete',
  'finished',
  'cancelled',
  'canceled',
  'dropped',
  'licensed',
};

/// True when [status] means the series has stopped releasing.
bool isFinishedStatus(String? status) {
  if (status == null) return false;
  return kFinishedStatuses.contains(status.trim().toLowerCase());
}

/// Library novels with a release estimate, soonest first.
final upcomingNovelsProvider = StreamProvider<List<NovelEntity>>((ref) {
  final db = ref.watch(databaseProvider);
  return (db.select(db.novels)
        ..where((t) => t.inLibrary.equals(true) & t.nextUpdate.isNotNull())
        ..orderBy([(t) => OrderingTerm.asc(t.nextUpdate)]))
      .watch()
      .map((rows) => rows.where((n) => !isFinishedStatus(n.status)).toList());
});

/// Which section of the Upcoming list a date belongs in.
enum UpcomingBucket { overdue, today, tomorrow, thisWeek, later }

/// Buckets [date] relative to [now].
///
/// Compares CALENDAR DAYS, not elapsed hours: a chapter due at 23:00
/// tonight is "today" even though it is 30 minutes away, and one due at
/// 01:00 tomorrow is "tomorrow" even though it is closer.
UpcomingBucket bucketFor(DateTime date, DateTime now) {
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(date.year, date.month, date.day);
  final diff = day.difference(today).inDays;
  if (diff < 0) return UpcomingBucket.overdue;
  if (diff == 0) return UpcomingBucket.today;
  if (diff == 1) return UpcomingBucket.tomorrow;
  if (diff <= 7) return UpcomingBucket.thisWeek;
  return UpcomingBucket.later;
}

/// Groups [novels] into buckets, preserving the soonest-first order and
/// dropping buckets that would be empty.
Map<UpcomingBucket, List<NovelEntity>> groupUpcoming(
  List<NovelEntity> novels,
  DateTime now,
) {
  final out = <UpcomingBucket, List<NovelEntity>>{};
  for (final n in novels) {
    final next = n.nextUpdate;
    if (next == null) continue;
    out.putIfAbsent(bucketFor(next, now), () => []).add(n);
  }
  return out;
}
