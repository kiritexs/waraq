// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Release-cadence estimation.
//
// This decides which novels a refresh SKIPS, so a wrong answer here is
// invisible until a user says "it never picks up new chapters". The
// tests therefore pin the behaviour that matters in the field: a
// weekly series reads as weekly even with a hiatus in it, a source that
// dumps many chapters at once isn't mistaken for a fast updater,
// undated chapters fall back gracefully, and an abandoned novel backs
// off instead of being polled forever.

import 'package:flutter_test/flutter_test.dart';
import 'package:novel/core/utils/fetch_interval.dart';

void main() {
  /// Dates [gaps] apart, newest last.
  List<DateTime> spaced(DateTime start, List<int> gaps) {
    final out = <DateTime>[start];
    var cur = start;
    for (final g in gaps) {
      cur = cur.add(Duration(days: g));
      out.add(cur);
    }
    return out;
  }

  final base = DateTime(2026, 5, 1);

  group('estimateFetchInterval', () {
    test('a weekly series reads as weekly', () {
      final dates = spaced(base, [7, 7, 7, 7]);
      expect(
        estimateFetchInterval(uploadDates: dates, fetchDates: const []),
        7,
      );
    });

    test('a daily series reads as daily', () {
      final dates = spaced(base, [1, 1, 1, 1, 1]);
      expect(
        estimateFetchInterval(uploadDates: dates, fetchDates: const []),
        1,
      );
    });

    test('one hiatus does not drag a weekly series out', () {
      // The reason for a MEDIAN: a mean over 7,7,90,7,7 would say ~24
      // days and the series would then be checked monthly.
      final dates = spaced(base, [7, 7, 90, 7, 7]);
      final interval = estimateFetchInterval(
        uploadDates: dates,
        fetchDates: const [],
      );
      expect(interval, lessThanOrEqualTo(8));
    });

    test('many chapters posted on one day count once', () {
      // A batch drop would otherwise look like a source updating many
      // times a day, and we would hammer it.
      final dates = [
        base,
        base.add(const Duration(hours: 1)),
        base.add(const Duration(hours: 5)),
        base.add(const Duration(days: 7)),
        base.add(const Duration(days: 14)),
        base.add(const Duration(days: 21)),
      ];
      expect(
        estimateFetchInterval(uploadDates: dates, fetchDates: const []),
        7,
      );
    });

    test('falls back to fetch dates when the source publishes none', () {
      final fetched = spaced(base, [3, 3, 3, 3]);
      expect(
        estimateFetchInterval(uploadDates: const [], fetchDates: fetched),
        3,
      );
    });

    test('falls back to 7 days with too little history', () {
      expect(
        estimateFetchInterval(uploadDates: const [], fetchDates: const []),
        kDefaultFetchIntervalDays,
      );
      expect(
        estimateFetchInterval(
          uploadDates: [base, base.add(const Duration(days: 2))],
          fetchDates: const [],
        ),
        kDefaultFetchIntervalDays,
      );
    });

    test('epoch-zero dates are ignored, not treated as 1970', () {
      // Plugins report 0 for "unknown". Counting it would invent a
      // ~20,000-day gap and peg every estimate at the maximum.
      final dates = [
        DateTime.fromMillisecondsSinceEpoch(0),
        ...spaced(base, [7, 7, 7]),
      ];
      expect(
        estimateFetchInterval(uploadDates: dates, fetchDates: const []),
        7,
      );
    });

    test('the estimate is clamped to a sane range', () {
      final yearly = spaced(DateTime(2020), [365, 365, 365]);
      expect(
        estimateFetchInterval(uploadDates: yearly, fetchDates: const []),
        kMaxFetchIntervalDays,
      );
      // Never zero — a zero interval would mean "check every refresh",
      // which is what this feature exists to avoid, and it would divide
      // by zero in the backoff.
      final sameDay = List.filled(5, base);
      expect(
        estimateFetchInterval(uploadDates: sameDay, fetchDates: const []),
        greaterThanOrEqualTo(1),
      );
    });
  });

  group('nextUpdateFor', () {
    test('an on-schedule novel is due one interval after the last drop', () {
      final next = nextUpdateFor(
        lastUpdate: base,
        interval: 7,
        now: base.add(const Duration(days: 1)),
      );
      expect(next, base.add(const Duration(days: 7)));
    });

    test('always lands in the future, never in the past', () {
      // For a novel last updated years ago, `lastUpdate + interval` is
      // long gone and would report "due" on every single refresh.
      final now = base.add(const Duration(days: 400));
      final next = nextUpdateFor(lastUpdate: base, interval: 7, now: now);
      expect(next.isAfter(now), isTrue);
    });

    test('an abandoned novel backs off instead of being polled forever', () {
      final fresh = nextUpdateFor(
        lastUpdate: base,
        interval: 2,
        now: base.add(const Duration(days: 2)),
      );
      final abandoned = nextUpdateFor(
        lastUpdate: base,
        interval: 2,
        now: base.add(const Duration(days: 300)),
      );
      final freshGap = fresh.difference(base).inDays;
      final abandonedGap = abandoned
          .difference(base.add(const Duration(days: 300)))
          .inDays;
      expect(abandonedGap, greaterThan(freshGap));
      expect(abandonedGap, lessThanOrEqualTo(kMaxFetchIntervalDays));
    });

    test('backoff terminates for every interval and elapsed time', () {
      // Guards the `while` loop in `_backOff`: an interval that never
      // reached the cap would hang the refresh, not just slow it.
      for (final interval in [1, 2, 3, 7, 14, 28]) {
        for (final days in [0, 1, 100, 10000]) {
          final next = nextUpdateFor(
            lastUpdate: base,
            interval: interval,
            now: base.add(Duration(days: days)),
          );
          expect(next.isAfter(base), isTrue);
        }
      }
    });
  });

  group('isDueForUpdate', () {
    test('a novel that was never estimated is always due', () {
      // Otherwise every novel added before this feature existed would
      // silently stop refreshing.
      expect(isDueForUpdate(null, base), isTrue);
    });

    test('due once inside the grace window, not before', () {
      final next = base.add(const Duration(days: 10));
      expect(isDueForUpdate(next, base), isFalse);
      expect(isDueForUpdate(next, base.add(const Duration(days: 8))), isFalse);
      // Grace: a day early still counts, so a refresh a few hours off
      // the estimate doesn't skip and then wait a whole cycle.
      expect(isDueForUpdate(next, base.add(const Duration(days: 9))), isTrue);
      expect(isDueForUpdate(next, base.add(const Duration(days: 30))), isTrue);
    });
  });
}
