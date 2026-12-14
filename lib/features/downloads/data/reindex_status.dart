// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Whether a downloads reindex is running right now.
//
// Exists so the app can SHOW that it is checking the folder. Without
// that, a sweep on a large library over SAF looks like the app has
// frozen for a few seconds, and a chapter quietly losing its downloaded
// badge looks like a bug rather than a correction.
//
// The flag is DEBOUNCED on the way up: a scan that finishes quickly must
// not flash a banner, because a banner that appears and vanishes reads
// as a glitch. Mihon debounces its equivalent by exactly one second
// ("Don't notify if it finishes quickly enough") and that is the right
// threshold — long enough to skip every fast local scan, short enough
// that a slow SAF walk is explained before the user wonders.

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

/// How long a reindex must run before it is worth telling the user
/// about.
const Duration kReindexVisibleAfter = Duration(seconds: 1);

class ReindexStatus extends Notifier<bool> {
  Timer? _showTimer;
  int _running = 0;

  @override
  bool build() {
    ref.onDispose(() => _showTimer?.cancel());
    return false;
  }

  /// Runs [task] with the status flag raised.
  ///
  /// Counts nested/overlapping runs so the startup sweep and a manual
  /// reindex can't switch each other off — the flag drops only when the
  /// last one finishes.
  Future<T> track<T>(Future<T> Function() task) async {
    _running++;
    if (_running == 1) {
      _showTimer?.cancel();
      _showTimer = Timer(kReindexVisibleAfter, () {
        // Re-check: the run may have finished inside the debounce, in
        // which case there is nothing to announce.
        if (_running > 0) state = true;
      });
    }
    try {
      return await task();
    } finally {
      _running--;
      if (_running == 0) {
        _showTimer?.cancel();
        _showTimer = null;
        state = false;
      }
    }
  }
}

/// True while a reindex has been running long enough to be worth
/// showing. False for fast scans, which finish inside the debounce.
final reindexStatusProvider = NotifierProvider<ReindexStatus, bool>(
  ReindexStatus.new,
);
