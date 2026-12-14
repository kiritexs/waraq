// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// The "not responding" rule.
//
// This badge is the app accusing a source of being broken, in a list the
// user picks from. Both mistakes are expensive: flagging a working
// source teaches people to ignore the badge, and failing to clear a
// stale flag leaves a permanent lie on the screen. So the cases pinned
// here are the boundaries — partial failure, recovery, and sources the
// sweep never looked at.

import 'package:flutter_test/flutter_test.dart';

import 'package:novel/core/utils/source_health.dart';

void main() {
  final now = DateTime(2026, 5, 20, 9);
  final earlier = DateTime(2026, 5, 18, 9);

  test('a source whose every novel failed is flagged', () {
    final out = resolveSourceHealth(
      current: const {},
      okBySource: const {},
      failBySource: const {'dead': 3},
      now: now,
    );
    expect(out, {'dead': now});
  });

  test('one failed novel out of several is NOT a failed source', () {
    // A pulled title or a moved URL. The source answered — it is fine.
    final out = resolveSourceHealth(
      current: const {},
      okBySource: const {'alive': 7},
      failBySource: const {'alive': 1},
      now: now,
    );
    expect(out, isEmpty);
  });

  test('the flag clears the moment the source answers again', () {
    final out = resolveSourceHealth(
      current: {'recovered': earlier},
      okBySource: const {'recovered': 1},
      failBySource: const {'recovered': 4},
      now: now,
    );
    expect(out, isEmpty);
  });

  test('an already-flagged source keeps its FIRST-noticed timestamp', () {
    // Otherwise "not responding since…" would reset on every refresh and
    // could never tell the user how long it has been down.
    final out = resolveSourceHealth(
      current: {'dead': earlier},
      okBySource: const {},
      failBySource: const {'dead': 2},
      now: now,
    );
    expect(out['dead'], earlier);
  });

  test('sources the sweep never touched are left alone', () {
    // A refresh of one category must not clear a flag it never tested,
    // nor invent one for a source with no library novels at all.
    final out = resolveSourceHealth(
      current: {'untested': earlier},
      okBySource: const {'other': 2},
      failBySource: const {},
      now: now,
    );
    expect(out, {'untested': earlier});
  });

  test('does not mutate the map it was given', () {
    final current = {'dead': earlier};
    resolveSourceHealth(
      current: current,
      okBySource: const {'dead': 1},
      failBySource: const {},
      now: now,
    );
    expect(current, {'dead': earlier});
  });
}
