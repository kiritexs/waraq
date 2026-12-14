// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Global logger. Import this file and use `log.d(...)`, `log.w(...)`, etc.
//
//   import 'package:novel/core/utils/logger.dart';
//   log.i('Plugin installed: $id');
//
// Levels (lowest → highest):
//   log.t   trace      — verbose, hot path stuff
//   log.d   debug      — useful while developing
//   log.i   info       — events worth knowing in production
//   log.w   warn       — recoverable problems
//   log.e   error      — caught exceptions, broken plugin runs
//   log.f   fatal      — unrecoverable, app is about to die
//
// Debug builds emit everything from trace up. Release builds suppress
// below `info` so noise doesn't leak into user-facing logs.

import 'package:flutter/foundation.dart';
import 'package:logger/logger.dart';

/// App-wide logger instance. Re-exports as `log` for easy at-call-site
/// readability (`log.d('...')` rather than `appLogger.d('...')`).
final Logger log = Logger(
  level: kDebugMode ? Level.trace : Level.info,
  printer: PrettyPrinter(
    methodCount: 0,
    errorMethodCount: 8,
    lineLength: 120,
    colors: !kIsWeb,
    printEmojis: false,
    dateTimeFormat: DateTimeFormat.none,
  ),
);
