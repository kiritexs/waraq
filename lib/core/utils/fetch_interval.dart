// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// How often a novel gets new chapters, and so when a library update needs
// to look at it again. With hundreds of novels, checking every one on
// every update costs minutes and a request to each site for nothing; most
// novels can be skipped until their next chapter is due.
//
// The rhythm is read from the days chapters appeared:
//   - each day counts once, so a site that posts ten chapters at once
//     doesn't look like it updates ten times a day;
//   - only the recent days count, so an old schedule doesn't linger;
//   - the typical gap is the MIDDLE one of those days (the median), so a
//     single long break doesn't turn a weekly novel into a monthly one;
//   - dates the source published are preferred; without enough of them,
//     the days Waraq first saw each chapter stand in.
// A novel that keeps missing its expected day is checked less and less
// often, up to [kMaxFetchIntervalDays], and never dropped.

import 'dart:math' as math;

/// The longest gap between two checks of a novel, in days.
const int kMaxFetchIntervalDays = 28;

/// The gap used while a novel has too little history to read one.
const int kDefaultFetchIntervalDays = 7;

/// A novel counts as due this many days before its expected day, so a
/// check a few hours early doesn't skip it.
const int kFetchGraceDays = 1;

/// How many of the most recent release days the rhythm is read from.
const int _recentDays = 6;

/// How many release days a rhythm needs: fewer, and the default is used
/// (and a source's own dates need this many before they are preferred).
const int _enoughDays = 3;

/// Missed checks in a row before the gap doubles.
const int _missesBeforeSlowing = 10;

/// The usual number of days between a novel's new chapters, from its
/// chapters' [uploadDates] (as the source dated them) and [fetchDates]
/// (when Waraq first saw them). Either may be empty.
int estimateFetchInterval({
  required Iterable<DateTime> uploadDates,
  required Iterable<DateTime> fetchDates,
}) {
  var days = _releaseDays(uploadDates);
  if (days.length < _enoughDays) {
    final seen = _releaseDays(fetchDates);
    if (seen.length > days.length) days = seen;
  }
  // One gap is a coincidence, not a rhythm.
  if (days.length < _enoughDays) return kDefaultFetchIntervalDays;

  final recent = days.take(_recentDays).toList();
  final gaps = <int>[
    for (var i = 0; i + 1 < recent.length; i++)
      recent[i].difference(recent[i + 1]).inDays,
  ]..sort();
  final middle = gaps[(gaps.length - 1) ~/ 2];
  return middle.clamp(1, kMaxFetchIntervalDays);
}

/// The distinct calendar days in [dates], newest first. Dates at or before
/// 1970 are "unknown" from a source, not real days.
List<DateTime> _releaseDays(Iterable<DateTime> dates) {
  final days = <DateTime>{
    for (final d in dates)
      if (d.millisecondsSinceEpoch > 0) DateTime(d.year, d.month, d.day),
  }.toList()..sort((a, b) => b.compareTo(a));
  return days;
}

/// When to check a novel next: the first expected day after [now],
/// counting from its newest chapter ([lastUpdate]) in steps of [interval]
/// days. Each [_missesBeforeSlowing] steps that passed with no new chapter
/// double the step, up to [kMaxFetchIntervalDays].
DateTime nextUpdateFor({
  required DateTime lastUpdate,
  required int interval,
  required DateTime now,
}) {
  final start = DateTime(lastUpdate.year, lastUpdate.month, lastUpdate.day);
  var step = interval.clamp(1, kMaxFetchIntervalDays);
  final elapsed = math.max(0, now.difference(start).inDays);
  final missed = elapsed ~/ step;
  for (var slow = missed ~/ _missesBeforeSlowing; slow > 0; slow--) {
    if (step >= kMaxFetchIntervalDays) break;
    step = math.min(step * 2, kMaxFetchIntervalDays);
  }
  var steps = elapsed ~/ step + 1;
  var next = start.add(Duration(days: steps * step));
  while (!next.isAfter(now)) {
    steps++;
    next = start.add(Duration(days: steps * step));
  }
  return next;
}

/// Whether a novel needs checking at [now]: never estimated
/// ([nextUpdate] null), or within [kFetchGraceDays] of its expected day.
bool isDueForUpdate(DateTime? nextUpdate, DateTime now) =>
    nextUpdate == null ||
    !now.isBefore(nextUpdate.subtract(const Duration(days: kFetchGraceDays)));
