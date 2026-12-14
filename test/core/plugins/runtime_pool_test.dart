// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Bounding the plugin runtime pool.
//
// The pool held one QuickJS runtime per plugin and evicted only when
// that plugin's SOURCE changed — so in practice it was unbounded. A
// global search fans out to every installed source, which meant a user
// with thirty extensions ended up with thirty live runtimes, each
// holding a JS heap and compiled bytecode, for the rest of the worker's
// life. One search was enough to get there, and nothing ever gave the
// memory back.
//
// The policy is tested rather than the pool, because a QuickJS runtime
// cannot be constructed in a unit test — the native library is not
// loadable here. `runtimeEvictionCandidates` exists as a pure function
// for exactly that reason.

import 'package:flutter_test/flutter_test.dart';

import 'package:novel/core/plugins/plugin_worker.dart';
import 'package:novel/features/search/ui/global_search_screen.dart';

void main() {
  final now = DateTime(2026, 5, 20, 12);

  PoolEntry entry(String key, int minutesAgo, {bool busy = false}) => (
    key: key,
    lastUsed: now.subtract(Duration(minutes: minutesAgo)),
    busy: busy,
  );

  test('an under-full pool evicts nothing', () {
    final entries = [
      for (var i = 0; i < kMaxPooledRuntimes - 1; i++) entry('p$i', i),
    ];
    expect(runtimeEvictionCandidates(entries), isEmpty);
  });

  test('a full pool drops the least recently used', () {
    final entries = [
      for (var i = 0; i < kMaxPooledRuntimes; i++) entry('p$i', i),
    ];
    // p0 was used most recently (0 minutes ago); the last index is the
    // coldest.
    expect(runtimeEvictionCandidates(entries), ['p${kMaxPooledRuntimes - 1}']);
  });

  test('an over-full pool is brought back under the bound', () {
    final entries = [
      for (var i = 0; i < kMaxPooledRuntimes + 3; i++) entry('p$i', i),
    ];
    final doomed = runtimeEvictionCandidates(entries);
    expect(
      entries.length - doomed.length,
      kMaxPooledRuntimes - 1,
      reason: 'must leave room for the entry about to be added',
    );
  });

  test('a BUSY runtime is never evicted', () {
    // A global search has every source in flight at once. Evicting one
    // of those disposes a runtime mid-invocation and fails a search the
    // user is watching.
    final entries = [
      for (var i = 0; i < kMaxPooledRuntimes; i++)
        entry('p$i', 100 - i, busy: i == kMaxPooledRuntimes - 1),
    ];
    // The busy one is also the coldest, so a policy that ignored `busy`
    // would pick it first.
    final doomed = runtimeEvictionCandidates(entries);
    expect(doomed, isNot(contains('p${kMaxPooledRuntimes - 1}')));
  });

  test('an entirely busy pool overshoots rather than breaking a call', () {
    // Temporarily exceeding the bound is much cheaper than a wrong
    // answer to a query the user is waiting on.
    final entries = [
      for (var i = 0; i < kMaxPooledRuntimes + 2; i++)
        entry('p$i', i, busy: true),
    ];
    expect(runtimeEvictionCandidates(entries), isEmpty);
  });

  test('eviction order is oldest-first, not map order', () {
    final entries = [
      entry('recent', 1),
      for (var i = 0; i < kMaxPooledRuntimes; i++) entry('p$i', 50 + i),
    ];
    final doomed = runtimeEvictionCandidates(entries);
    expect(doomed, isNot(contains('recent')));
    expect(doomed.first, 'p${kMaxPooledRuntimes - 1}');
  });

  test('a single search cannot churn the pool it just filled', () {
    // If the fan-out ever exceeded the bound, every search would evict
    // runtimes it was still about to need — turning the cache into pure
    // overhead.
    expect(
      kSearchConcurrency,
      lessThanOrEqualTo(kMaxPooledRuntimes),
      reason: 'search concurrency outgrew the runtime pool',
    );
  });
}
