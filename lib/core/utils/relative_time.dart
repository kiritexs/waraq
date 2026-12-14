// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// How long ago, said the app's one way: "5m" / "٥ د"-style compact units
// for list rows and subtitles, and a short date once it is a week old.
//
// Before this there were three hand-rolled copies (Updates, History,
// Extension repos), all with English units — an Arabic screen read
// "12m", "3h ago". The units now come from the ARB files.

import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';

import '../../l10n/generated/app_localizations.dart';

/// [when] relative to [now] (default: the clock), compact:
/// under a minute → [justNow] (default "now"), then minutes, hours, days,
/// and from a week on a localized short date ("Nov 29" / "٢٩ نوفمبر").
/// [withYear] adds the year to that date (for things that can be old).
String compactAgo(
  BuildContext context,
  DateTime when, {
  DateTime? now,
  String? justNow,
  bool withYear = false,
}) {
  final t = AppLocalizations.of(context);
  final diff = (now ?? DateTime.now()).difference(when);
  if (diff.inMinutes < 1) return justNow ?? t.timeShortNow;
  if (diff.inMinutes < 60) return t.timeShortMinutes(diff.inMinutes);
  if (diff.inHours < 24) return t.timeShortHours(diff.inHours);
  if (diff.inDays < 7) return t.timeShortDays(diff.inDays);
  final locale = Localizations.localeOf(context).toString();
  DateFormat format(String? l) =>
      withYear ? DateFormat.yMMMd(l) : DateFormat.MMMd(l);
  try {
    return format(locale).format(when);
  } catch (_) {
    return format(null).format(when);
  }
}

/// The clock time of [when] in the user's language — "10:40 PM",
/// "10:40 م" — or 24-hour when the device is set to it.
String clockTime(BuildContext context, DateTime when) {
  final locale = Localizations.localeOf(context).toString();
  final pattern = MediaQuery.alwaysUse24HourFormatOf(context)
      ? DateFormat.Hm
      : DateFormat.jm;
  try {
    return pattern(locale).format(when);
  } catch (_) {
    return pattern(null).format(when);
  }
}
