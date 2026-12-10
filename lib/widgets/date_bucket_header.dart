// Date groups for a newest-first list — Today / Yesterday / Earlier this
// week / Earlier — and their pinned section header. Shared by History
// (grouped by when a chapter was read) and Updates (by when it arrived).

import 'package:material_ui/material_ui.dart';

import '../core/theme/spacing.dart';
import '../l10n/generated/app_localizations.dart';

enum DateBucket {
  today,
  yesterday,
  thisWeek,
  earlier;

  /// The bucket [when] falls in, seen from [now].
  ///
  /// Calendar days, not 24-hour steps: the day a clock changes is 23 or 25
  /// hours long, and `today - 24h` then lands at 01:00 or 23:00 — the first
  /// hour of yesterday went to "this week", or the last hour of the day
  /// before into "yesterday". Seen on the day after Egypt left daylight
  /// saving.
  static DateBucket of(DateTime when, DateTime now) {
    final date = DateTime(when.year, when.month, when.day);
    if (!date.isBefore(DateTime(now.year, now.month, now.day))) return today;
    if (!date.isBefore(DateTime(now.year, now.month, now.day - 1))) {
      return yesterday;
    }
    if (!date.isBefore(DateTime(now.year, now.month, now.day - 7))) {
      return thisWeek;
    }
    return earlier;
  }

  /// [items] grouped by bucket, in Today -> Earlier order when [items] is
  /// newest first.
  static Map<DateBucket, List<T>> group<T>(
    Iterable<T> items,
    DateTime Function(T item) dateOf, {
    DateTime? now,
  }) {
    final at = now ?? DateTime.now();
    final groups = <DateBucket, List<T>>{};
    for (final item in items) {
      groups.putIfAbsent(of(dateOf(item), at), () => []).add(item);
    }
    return groups;
  }

  String label(AppLocalizations t) => switch (this) {
    today => t.historyGroupToday,
    yesterday => t.historyGroupYesterday,
    thisWeek => t.historyGroupThisWeek,
    earlier => t.historyGroupEarlier,
  };
}

/// The pinned header of one [DateBucket].
///
/// A sliver header needs a fixed extent, so the extent follows the text
/// scale: a fixed 36 dp clipped the label at 2x text.
class DateBucketHeaderDelegate extends SliverPersistentHeaderDelegate {
  DateBucketHeaderDelegate({required this.bucket, required this.textScaler});

  final DateBucket bucket;
  final TextScaler textScaler;

  /// The label's line (labelMedium is 12 sp on a 16 sp line), scaled,
  /// plus the vertical padding — 36 dp at 1x.
  double get _extent => textScaler.scale(16) + 2 * AppSpacing.sm + 4;

  @override
  double get minExtent => _extent;

  @override
  double get maxExtent => _extent;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlaps) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      // Opaque — rows scrolling under the pinned header are masked, not
      // shown through.
      color: scheme.surfaceContainerHighest,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.sm,
      ),
      alignment: AlignmentDirectional.centerStart,
      child: Text(
        bucket.label(t),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: Theme.of(context).textTheme.labelMedium?.copyWith(
          color: scheme.onSurfaceVariant,
          letterSpacing: 0.5,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  @override
  bool shouldRebuild(covariant DateBucketHeaderDelegate oldDelegate) =>
      oldDelegate.bucket != bucket || oldDelegate.textScaler != textScaler;
}
