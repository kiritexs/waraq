// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// A file size for people: "46 MB", "3.2 MB", "180 KB".

import 'package:intl/intl.dart';

/// [bytes] as KB / MB / GB with at most one decimal below 10.
String formatBytes(int bytes, {String? locale}) {
  const units = ['B', 'KB', 'MB', 'GB'];
  var value = bytes.toDouble();
  var unit = 0;
  while (value >= 1024 && unit < units.length - 1) {
    value /= 1024;
    unit++;
  }
  final pattern = unit == 0 || value >= 10 ? '#,##0' : '#,##0.#';
  String number;
  try {
    number = NumberFormat(pattern, locale).format(value);
  } catch (_) {
    number = NumberFormat(pattern).format(value);
  }
  return '$number ${units[unit]}';
}
