// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Which sources count as "not responding", as a pure function.
//
// The rule is deliberately conservative: a source is only flagged when
// EVERY library novel on it failed in a sweep. One novel failing is a
// dead page — a title pulled from the site, a URL that moved — and
// labelling the whole source over it would put a permanent badge on
// perfectly working sources, which is how a warning stops being read.
//
// Kept out of the refresh service so the rule can be tested without a
// database, a plugin engine or a network fake — the three things that
// would otherwise stand between this decision and a test.

/// Updates [current] (`sourceId -> first noticed`) from one sweep's
/// per-source tallies.
///
/// Sources absent from BOTH tallies are left exactly as they were: a
/// sweep that never touched a source has learned nothing about it, and
/// silently clearing its flag would make a filtered refresh look like a
/// recovery.
Map<String, DateTime> resolveSourceHealth({
  required Map<String, DateTime> current,
  required Map<String, int> okBySource,
  required Map<String, int> failBySource,
  required DateTime now,
}) {
  final next = Map<String, DateTime>.from(current);
  for (final sourceId in {...okBySource.keys, ...failBySource.keys}) {
    final dead =
        (okBySource[sourceId] ?? 0) == 0 && (failBySource[sourceId] ?? 0) > 0;
    if (dead) {
      // Keep the FIRST time it went quiet, not the latest sweep — "not
      // responding since Tuesday" is information; "not responding since
      // 30 seconds ago" is just the clock.
      next.putIfAbsent(sourceId, () => now);
    } else {
      next.remove(sourceId);
    }
  }
  return next;
}
