// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Tiny semver-flavoured version comparator.
//
// Plugin manifests carry a `version` string like `"1.0.0"` or `"2.3.1"`.
// We don't ship support for pre-release tags or build metadata — plugins
// that need that complexity can wait until we hit the case.
//
// The comparator parses each version into a list of integers split on
// `.`, ignores anything past the first `-` / `+`, and compares
// lexicographically. Non-numeric components are treated as `0` so
// garbage versions sort below valid ones rather than throwing.
//
// Returns the same sign convention as `Comparable.compareTo`:
//   < 0  → a is older than b
//   == 0 → equal
//   > 0  → a is newer than b

int compareVersions(String a, String b) {
  final ax = _parts(a);
  final bx = _parts(b);
  final n = ax.length > bx.length ? ax.length : bx.length;
  for (var i = 0; i < n; i++) {
    final ai = i < ax.length ? ax[i] : 0;
    final bi = i < bx.length ? bx[i] : 0;
    if (ai != bi) return ai - bi;
  }
  return 0;
}

/// True iff [candidate] is strictly newer than [baseline]. Convenience
/// over [compareVersions] for the "update available?" check.
bool isNewerVersion(String candidate, String baseline) {
  return compareVersions(candidate, baseline) > 0;
}

List<int> _parts(String raw) {
  // Strip a leading `v`/`V` (e.g. `v1.2.0`) so it doesn't parse to 0 and
  // sort as the oldest possible version, then strip pre-release and build
  // metadata — we don't compare them.
  final core = raw
      .trim()
      .replaceFirst(RegExp(r'^[vV]'), '')
      .split(RegExp(r'[-+]'))
      .first
      .trim();
  if (core.isEmpty) return const [];
  return core
      .split('.')
      .map((p) => int.tryParse(p) ?? 0)
      .toList(growable: false);
}
