// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// How often the library is checked in the background, and under what
// conditions.
//
// The interval set is Mihon's, and the shape of the restrictions is
// too, because both are shaped by what Android will actually honour
// rather than by what sounds nice. WorkManager's minimum period is 15
// minutes and it batches aggressively, so an "every hour" option would
// be a promise the OS routinely breaks — the shortest offered here is
// 12 hours, which the system can generally keep.
//
// Restrictions are CONSTRAINTS handed to the scheduler, not checks the
// app performs when it wakes. That matters: a constraint means the work
// is not started at all until it holds, so a user who picks "on Wi-Fi"
// never pays for a check on mobile data, even a cancelled one.

import 'dart:convert';

import 'package:flutter/foundation.dart';

/// Never means "do not schedule anything" — not "schedule it and skip".
enum AutoUpdateInterval {
  never('never', null),
  every12h('12h', Duration(hours: 12)),
  daily('daily', Duration(days: 1)),
  every2Days('2d', Duration(days: 2)),
  weekly('weekly', Duration(days: 7));

  const AutoUpdateInterval(this.key, this.period);

  final String key;

  /// Null for [never]; otherwise the period handed to the scheduler.
  final Duration? period;

  bool get isEnabled => period != null;

  static AutoUpdateInterval fromKey(String? key) {
    for (final v in AutoUpdateInterval.values) {
      if (v.key == key) return v;
    }
    // Default OFF. Background work costs battery and data on a device
    // the user has not yet decided to trust us with — it should be a
    // choice, not something they discover in a battery report.
    return AutoUpdateInterval.never;
  }
}

/// Conditions that must hold before a scheduled check may start.
class UpdateRestrictions {
  const UpdateRestrictions({this.wifiOnly = true, this.chargingOnly = false});

  /// Defaults ON. Checking a large library pulls a request per novel,
  /// and doing that on someone's metered connection without asking is
  /// the kind of default that shows up on a bill.
  final bool wifiOnly;

  final bool chargingOnly;

  UpdateRestrictions copyWith({bool? wifiOnly, bool? chargingOnly}) =>
      UpdateRestrictions(
        wifiOnly: wifiOnly ?? this.wifiOnly,
        chargingOnly: chargingOnly ?? this.chargingOnly,
      );
}

/// Mihon's "Smart update": novels a library update leaves alone.
///
/// Every rule applies to manual updates as well as scheduled ones — the
/// point is fewer requests to sites that never agreed to be polled, and a
/// pull-to-refresh hits them exactly as hard as a scheduled check does.
/// Mihon ships all four on, and so do we: a user who wants a novel
/// checked regardless can open it, which always fetches.
enum SmartUpdateRule {
  /// The novel still has unread chapters — new ones can wait until the
  /// reader catches up.
  skipUnread('unread'),

  /// The novel has chapters but none has been read yet.
  skipNotStarted('not_started'),

  /// The source marks the novel completed.
  skipCompleted('completed'),

  /// The predicted next release (see `fetch_interval.dart`) is more than a
  /// day away. A novel with no prediction yet is always due.
  skipNotDue('not_due');

  const SmartUpdateRule(this.key);

  final String key;

  static const Set<SmartUpdateRule> defaults = {
    skipUnread,
    skipNotStarted,
    skipCompleted,
    skipNotDue,
  };

  /// Comma-separated [key]s. Null (never written) is [defaults]; an empty
  /// string is the user having turned every rule off, which is a real
  /// choice and must not snap back to the defaults.
  static Set<SmartUpdateRule> decode(String? raw) {
    if (raw == null) return defaults;
    final keys = raw.split(',').map((k) => k.trim()).toSet();
    return {
      for (final rule in SmartUpdateRule.values)
        if (keys.contains(rule.key)) rule,
    };
  }

  static String encode(Set<SmartUpdateRule> rules) => [
    for (final rule in SmartUpdateRule.values)
      if (rules.contains(rule)) rule.key,
  ].join(',');
}

/// Which library categories something applies to — the library update,
/// or downloading new chapters.
///
/// Mihon's semantics: an empty [included] means every category, and
/// [excluded] wins over [included] — a novel in both an included and an
/// excluded category is left out, because "never touch these" is the
/// stronger statement. A novel in no category counts as being in
/// [uncategorized], so it can be included or excluded like any other.
class CategoryScope {
  const CategoryScope({this.included = const {}, this.excluded = const {}});

  /// Stands for "in no category". Category ids are SQLite autoincrement
  /// keys and start at 1, so 0 can never be a real one.
  static const int uncategorized = 0;

  final Set<int> included;
  final Set<int> excluded;

  bool get isUnrestricted => included.isEmpty && excluded.isEmpty;

  /// Whether a novel in [categoryIds] is in scope.
  bool allows(Set<int> categoryIds) {
    final ids = categoryIds.isEmpty ? const {uncategorized} : categoryIds;
    if (ids.any(excluded.contains)) return false;
    return included.isEmpty || ids.any(included.contains);
  }

  /// A copy with [categoryId] moved into [included], [excluded], or
  /// neither — the three states of the include/exclude picker.
  CategoryScope withCategory(
    int categoryId, {
    bool include = false,
    bool exclude = false,
  }) {
    final inc = {...included}..remove(categoryId);
    final exc = {...excluded}..remove(categoryId);
    // Both asked for: exclude wins, as it does in [allows].
    if (exclude) {
      exc.add(categoryId);
    } else if (include) {
      inc.add(categoryId);
    }
    return CategoryScope(included: inc, excluded: exc);
  }

  /// Drops ids that no longer name a category (deleted since they were
  /// picked), keeping [uncategorized].
  CategoryScope restrictedTo(Set<int> existingIds) {
    bool keep(int id) => id == uncategorized || existingIds.contains(id);
    return CategoryScope(
      included: included.where(keep).toSet(),
      excluded: excluded.where(keep).toSet(),
    );
  }

  /// `{"in":[…],"ex":[…]}`. Anything unreadable is the unrestricted
  /// scope — a corrupt setting must widen, never silently narrow, what
  /// gets updated.
  static CategoryScope decode(String? raw) {
    if (raw == null || raw.isEmpty) return const CategoryScope();
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return const CategoryScope();
      Set<int> ids(Object? list) => {
        if (list is List)
          for (final v in list)
            if (v is int) v,
      };
      return CategoryScope(
        included: ids(decoded['in']),
        excluded: ids(decoded['ex']),
      );
    } on FormatException {
      return const CategoryScope();
    }
  }

  String encode() => jsonEncode({
    'in': included.toList()..sort(),
    'ex': excluded.toList()..sort(),
  });

  @override
  bool operator ==(Object other) =>
      other is CategoryScope &&
      setEquals(other.included, included) &&
      setEquals(other.excluded, excluded);

  @override
  int get hashCode => Object.hash(
    Object.hashAllUnordered(included),
    Object.hashAllUnordered(excluded),
  );
}

/// Which categories of notification the user wants, independent of the
/// OS permission.
///
/// Kept separate from the system permission on purpose: "allowed but
/// not wanted" is a real state, and routing it through the OS settings
/// screen for a single category is a worse experience than a switch in
/// the app.
class NotificationPrefs {
  const NotificationPrefs({this.newChapters = true, this.downloads = true});

  final bool newChapters;
  final bool downloads;

  NotificationPrefs copyWith({bool? newChapters, bool? downloads}) =>
      NotificationPrefs(
        newChapters: newChapters ?? this.newChapters,
        downloads: downloads ?? this.downloads,
      );
}
