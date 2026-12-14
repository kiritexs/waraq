// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// The time and battery level, for full-screen reading.
//
// Full screen hides the system's status bar, and with it the clock and the
// battery — exactly the two things someone an hour into a chapter wants
// to glance at. LNReader, Readest, KOReader and Kindle all put them back
// inside the page. Shown by the reader only while its own chrome is
// hidden AND the system bars went with it; anywhere the system still
// shows a clock, this would just repeat it.

import 'dart:async';

import 'package:battery_plus/battery_plus.dart';
import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart' show NumberFormat;

/// The battery level, 0–100, or null where there is no battery to report
/// (a desktop PC) or it cannot be read. Swapped in tests, where the
/// platform plugin is absent.
@visibleForTesting
Future<int?> Function() readerBatteryLevel = _platformBatteryLevel;

Future<int?> _platformBatteryLevel() async {
  try {
    final level = await Battery().batteryLevel;
    // Windows answers -1 for "no system battery".
    return level >= 0 && level <= 100 ? level : null;
  } catch (_) {
    return null;
  }
}

class ReaderStatusLine extends StatefulWidget {
  const ReaderStatusLine({
    super.key,
    required this.textColor,
    required this.backgroundColor,
  });

  final Color? textColor;
  final Color? backgroundColor;

  @override
  State<ReaderStatusLine> createState() => _ReaderStatusLineState();
}

class _ReaderStatusLineState extends State<ReaderStatusLine> {
  DateTime _now = DateTime.now();
  int? _battery;
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    unawaited(_readBattery());
    _scheduleTick();
  }

  /// Next tick on the minute boundary, so the clock turns over when the
  /// system's would rather than up to a minute late. The battery is read
  /// on the same tick: it moves by about a percent every few minutes, and
  /// a minute is plenty.
  void _scheduleTick() {
    final now = DateTime.now();
    final untilNextMinute = Duration(
      seconds: 60 - now.second,
      milliseconds: -now.millisecond,
    );
    _tick = Timer(untilNextMinute, () {
      if (!mounted) return;
      setState(() => _now = DateTime.now());
      unawaited(_readBattery());
      _scheduleTick();
    });
  }

  Future<void> _readBattery() async {
    final level = await readerBatteryLevel();
    if (!mounted) return;
    setState(() => _battery = level);
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final time = MaterialLocalizations.of(context).formatTimeOfDay(
      TimeOfDay.fromDateTime(_now),
      alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
    );
    final battery = _battery;
    final percent = battery == null
        ? null
        : NumberFormat.percentPattern(
            Localizations.localeOf(context).toLanguageTag(),
          ).format(battery / 100);
    final fg =
        widget.textColor ?? Theme.of(context).colorScheme.onSurfaceVariant;
    return DecoratedBox(
      // Opaque, in the page's own colour: the text scrolls underneath it.
      decoration: BoxDecoration(
        color: widget.backgroundColor ?? Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        child: Text(
          percent == null ? time : '$time  ·  $percent',
          style: Theme.of(
            context,
          ).textTheme.labelSmall?.copyWith(color: fg.withValues(alpha: 0.7)),
        ),
      ),
    );
  }
}
