// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Cross-screen "we're inside a Dio retry" signal.
//
// The retry interceptor in `app_dio.dart` flips the [activeRetries]
// counter on while it's waiting out the backoff + firing the second
// attempt, and off again when that attempt settles. UI surfaces that
// would otherwise show a generic spinner during the retry window
// observe the counter via `ValueListenableBuilder` so the user gets a
// small "Retrying…" caption instead of an unexplained stuck-looking
// progress indicator.
//
// Why a counter and not a bool: two requests on the same screen (e.g.
// a parallel `getPopular` + a warmup) could both be in a retry window
// simultaneously. A bool would flicker off when the first ends even
// though the second is still retrying; an int avoids that.

import 'package:flutter/foundation.dart';

/// Process-wide singleton — there's only one Dio + one retry
/// interceptor in the app, so a single notifier is the right shape.
class NetworkRetryStatus {
  NetworkRetryStatus._();

  static final NetworkRetryStatus instance = NetworkRetryStatus._();

  /// Number of retry attempts currently inside their backoff + fetch.
  /// `> 0` ⇒ at least one in flight, UI should hint "Retrying…".
  final ValueNotifier<int> activeRetries = ValueNotifier(0);

  /// Convenience boolean view of [activeRetries].
  bool get isRetrying => activeRetries.value > 0;

  /// Called by the retry interceptor right before sleeping out the
  /// backoff so the indicator covers the WHOLE retry window (delay +
  /// the second attempt's network time), not just the network half.
  void begin() => activeRetries.value = activeRetries.value + 1;

  /// Paired with [begin]. Defensive clamp at zero so an unbalanced
  /// `end` from an unexpected code path can never wedge the counter
  /// negative (which would make `isRetrying` permanently false).
  void end() {
    final n = activeRetries.value;
    if (n > 0) activeRetries.value = n - 1;
  }
}
