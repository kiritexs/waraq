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
