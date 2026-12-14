// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Day groups for a newest-first list, and their header line. Shared by
// History (grouped by when a chapter was read) and Updates (by when it
// arrived).
//
// Mihon's model (user-picked, 2026-12-13): one quiet line per day —
// Today, Yesterday, the weekday within the last week, then the date — in
// muted semibold text with no band, scrolling away with the list. The
// first version was a pinned full-width band in a lighter surface; in
// the dark themes it read as a heavy bar cutting the list.

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../core/theme/spacing.dart';
import '../l10n/generated/app_localizations.dart';

/// The calendar day [when] falls on (local midnight).
DateTime dayOf(DateTime when) => DateTime(when.year, when.month, when.day);

/// [items] grouped by calendar day, in the order they come — newest day
/// first when [items] is newest first (a map literal keeps insertion
/// order).
Map<DateTime, List<T>> groupByDay<T>(
  Iterable<T> items,
  DateTime Function(T item) dateOf,
) {
  final groups = <DateTime, List<T>>{};
  for (final item in items) {
    groups.putIfAbsent(dayOf(dateOf(item)), () => []).add(item);
  }
  return groups;
}

/// Whole calendar days from [day] to [today].
///
/// Counted on UTC dates, never as 24-hour steps: the day a clock changes
/// is 23 or 25 hours long, and `today - 24h` then lands an hour inside
/// the wrong day. Seen on the day after Egypt left daylight saving.
int _daysBetween(DateTime day, DateTime today) => DateTime.utc(
  today.year,
  today.month,
  today.day,
).difference(DateTime.utc(day.year, day.month, day.day)).inDays;

/// The line for [day], seen from [now]: "Today", "Yesterday", the weekday
/// for the rest of the last week ("Wednesday"), then the date ("3 Dec"),
/// with its year when it is not this year's.
String dayLabel(BuildContext context, DateTime day, {DateTime? now}) {
  final t = AppLocalizations.of(context);
  final today = now ?? DateTime.now();
  final days = _daysBetween(day, today);
  // Today and anything dated ahead of the clock read as today.
  if (days <= 0) return t.historyGroupToday;
  if (days == 1) return t.historyGroupYesterday;
  final locale = Localizations.localeOf(context).toString();
  String format(DateFormat Function(String? locale) pattern) {
    try {
      return pattern(locale).format(day);
    } catch (_) {
      return pattern(null).format(day);
    }
  }

  if (days < 7) return format(DateFormat.EEEE);
  return day.year == today.year
      ? format(DateFormat.MMMd)
      : format(DateFormat.yMMMd);
}

/// One day's line: quiet text, no band, scrolling with the list.
class DateGroupHeader extends StatelessWidget {
  const DateGroupHeader({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      header: true,
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(
          AppSpacing.lg,
          AppSpacing.md,
          AppSpacing.lg,
          AppSpacing.xs,
        ),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: scheme.onSurfaceVariant,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}
