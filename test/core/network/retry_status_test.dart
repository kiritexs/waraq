// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// NetworkRetryStatus — the begin/end counter that drives the
// "Retrying…" caption. Pins the balance + the clamp-at-zero guard.

import 'package:flutter_test/flutter_test.dart';
import 'package:novel/core/network/retry_status.dart';

void main() {
  final s = NetworkRetryStatus.instance;

  setUp(() {
    // Drain any residual count from a prior test.
    while (s.isRetrying) {
      s.end();
    }
  });

  test('starts idle', () {
    expect(s.isRetrying, isFalse);
    expect(s.activeRetries.value, 0);
  });

  test('begin → isRetrying, end → idle', () {
    s.begin();
    expect(s.isRetrying, isTrue);
    expect(s.activeRetries.value, 1);
    s.end();
    expect(s.isRetrying, isFalse);
  });

  test('two concurrent retries need two ends (no early flicker)', () {
    s.begin();
    s.begin();
    expect(s.activeRetries.value, 2);
    s.end();
    expect(s.isRetrying, isTrue, reason: 'one still in flight');
    s.end();
    expect(s.isRetrying, isFalse);
  });

  test('end() clamps at zero — an unbalanced end never goes negative', () {
    s.end();
    s.end();
    expect(s.activeRetries.value, 0);
  });
}
