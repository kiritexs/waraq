// SPDX-License-Identifier: Apache-2.0
// Ported from Mihon (https://github.com/mihonapp/mihon),
// domain/src/main/java/tachiyomi/domain/manga/interactor/FetchInterval.kt.
// Copyright © 2015 Javier Tomás
// Copyright © 2024 Mihon Open Source Project
// Licensed under the Apache License, Version 2.0; see
// LICENSES/Apache-2.0.txt. This file stays under that licence, not
// Waraq's (LICENSE, Section 5).
// Changed by Kiritex, 2026: translated from Kotlin to Dart and adapted
// to Waraq, as described below.
//
// Predicts when a novel's next chapter is due, so a library refresh can
// skip the ones that can't possibly have anything new.
//
// WHY
// ---
// A library refresh costs one round-trip per novel. At 30 novels that's
// invisible; at 300 it's minutes of waiting and 300 requests fired at
// sources that mostly have nothing new. This is the piece that makes a
// large library viable — and it's the polite thing to do to the sites
// novels are read from.
//
// HOW
// ---
// A port of Mihon's `FetchInterval` interactor. The estimate is the
// MEDIAN gap between the last few distinct chapter upload dates:
//
//   * median, not mean, so one 90-day hiatus in an otherwise weekly
//     series doesn't push the estimate out to a month
//   * DISTINCT dates, because a source that dumps 12 chapters on one day
//     would otherwise look like it updates 12 times a day
//   * upload dates preferred, falling back to when WE first saw each
//     chapter (`dateFetch`) for sources that don't publish dates at all,
//     and finally to a flat 7 days
//
// Dead novels back off on their own: [nextUpdateFor] widens the interval
// when many checks in a row have found nothing, capped at
// [kMaxFetchIntervalDays], so an abandoned series drifts from daily to
// monthly instead of being polled forever.
//
// Everything here is pure — no Drift, no clock reads — so it is
// exhaustively testable and the caller owns "now".

/// Upper bound on the estimate, in days. Past this, checking more often
/// buys nothing: a series that hasn't updated in a month isn't going to
/// be caught out by a 29-day poll.
const int kMaxFetchIntervalDays = 28;

/// Fallback when there aren't enough dated chapters to infer anything.
const int kDefaultFetchIntervalDays = 7;

/// How many days either side of `nextUpdate` still counts as "due".
///
/// Without a grace window, a novel whose estimate lands at 03:00 would be
/// skipped by a refresh at 02:00 and again by one at 23:00 the next day
/// if the estimate rolled forward. A day of slack removes that whole
/// class of off-by-a-few-hours misses.
const int kFetchGraceDays = 1;

/// Estimates the gap between releases, in days, from a novel's chapters.
///
/// [uploadDates] and [fetchDates] are per-chapter timestamps; either may
/// be empty. Both are reduced to distinct CALENDAR days before the gaps
/// are measured, so several chapters posted on one day count once.
int estimateFetchInterval({
  required Iterable<DateTime> uploadDates,
  required Iterable<DateTime> fetchDates,
}) {
  // Mihon widens the sample for longer-running series: a novel with a
  // handful of chapters has little history to average, so it looks at
  // fewer gaps and reacts faster.
  final totalKnown = uploadDates.length;
  final window = totalKnown <= 8 ? 3 : 10;

  final fromUpload = _recentDistinctDays(uploadDates, window);
  if (fromUpload.length >= 3) return _medianGap(fromUpload);

  final fromFetch = _recentDistinctDays(fetchDates, window);
  if (fromFetch.length >= 3) return _medianGap(fromFetch);

  return kDefaultFetchIntervalDays;
}

/// The [window] most recent distinct calendar days, newest first.
List<DateTime> _recentDistinctDays(Iterable<DateTime> dates, int window) {
  final days = <DateTime>{};
  final sorted = dates.toList()..sort((a, b) => b.compareTo(a));
  for (final d in sorted) {
    // Epoch-zero and negative timestamps mean "the source gave us
    // nothing", not "released in 1970" — including them would invent a
    // 20,000-day gap and peg every estimate at the maximum.
    if (d.millisecondsSinceEpoch <= 0) continue;
    days.add(DateTime(d.year, d.month, d.day));
    if (days.length >= window) break;
  }
  return days.toList();
}

/// Median of the gaps between consecutive days in [newestFirst].
int _medianGap(List<DateTime> newestFirst) {
  final gaps = <int>[];
  for (var i = 0; i < newestFirst.length - 1; i++) {
    gaps.add(newestFirst[i].difference(newestFirst[i + 1]).inDays);
  }
  if (gaps.isEmpty) return kDefaultFetchIntervalDays;
  gaps.sort();
  // Lower median on an even count — matches upstream's
  // `ranges[(size - 1) / 2]` integer division, and erring toward the
  // shorter gap means we check slightly too often rather than miss a
  // release.
  final median = gaps[(gaps.length - 1) ~/ 2];
  return median.clamp(1, kMaxFetchIntervalDays);
}

/// When this novel should next be checked.
///
/// [lastUpdate] is when a new chapter last actually appeared. [now] is
/// injected so callers (and tests) own the clock.
///
/// Missed checks widen the interval: each full [interval] elapsed since
/// [lastUpdate] without a release is one missed cycle, and past
/// [_backoffAfterMissedCycles] the spacing doubles — repeatedly, up to
/// [kMaxFetchIntervalDays]. A series that stops updating therefore stops
/// costing requests, without ever being dropped entirely.
DateTime nextUpdateFor({
  required DateTime lastUpdate,
  required int interval,
  required DateTime now,
}) {
  final base = interval.clamp(1, kMaxFetchIntervalDays);
  final daysSince = now.difference(lastUpdate).inDays;
  final effective = _backOff(base, daysSince);
  // Land on the next boundary strictly after `now`, not on `lastUpdate +
  // interval` — for a long-abandoned novel the latter is far in the past
  // and would report "due" forever.
  final cycles = daysSince <= 0 ? 0 : daysSince ~/ effective;
  return lastUpdate.add(Duration(days: (cycles + 1) * effective));
}

/// Consecutive missed cycles tolerated before the interval doubles.
const int _backoffAfterMissedCycles = 10;

int _backOff(int interval, int daysSince) {
  var current = interval;
  while (current < kMaxFetchIntervalDays) {
    final cycles = daysSince ~/ current;
    if (cycles <= _backoffAfterMissedCycles) break;
    current *= 2;
  }
  return current.clamp(1, kMaxFetchIntervalDays);
}

/// Whether a novel is due for a refresh at [now].
///
/// Null [nextUpdate] means "never estimated" — always due, so a novel
/// added before this feature existed isn't stuck unrefreshed.
bool isDueForUpdate(DateTime? nextUpdate, DateTime now) {
  if (nextUpdate == null) return true;
  return !now.isBefore(
    nextUpdate.subtract(const Duration(days: kFetchGraceDays)),
  );
}
