// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// A copy-pasteable snapshot of what the app is running on.
//
// WHY
// ---
// Almost every bug report for a plugin-driven reader is "source X
// stopped working". Answering it needs to know the app version, the OS,
// the device (Xiaomi's MIUI in particular changes behaviour), and —
// crucially — WHICH PLUGINS are installed and at what versions, since
// the actual fault is usually a site changing its markup out from under
// one plugin.
//
// Mihon does the same thing behind a tap on the version row in About,
// and it is the single highest-leverage triage tool in the app: one
// paste from the user replaces a dozen back-and-forth questions.
//
// PRIVACY: deliberately nothing identifying. No installation id, no
// paths, no URLs, no library contents — just versions and hardware. The
// user is going to paste this into a public issue tracker, so anything
// in here should be something they'd be comfortable making public.

import 'dart:io';

import 'package:drift/drift.dart';

import '../database/database.dart';

/// Builds the debug block. [appVersion] comes from the About screen's
/// facts so there is one place that knows the version.
Future<String> buildDebugInfo({
  required AppDatabase db,
  required String appVersion,
}) async {
  final lines = <String>[
    'Waraq: $appVersion',
    'Platform: ${_platformLine()}',
    'Locale: ${Platform.localeName}',
    'Dart: ${Platform.version.split(' ').first}',
  ];

  final plugins = await _pluginLines(db);
  lines
    ..add('')
    ..addAll(plugins);
  return lines.join('\n');
}

String _platformLine() {
  final os = Platform.operatingSystem;
  final version = Platform.operatingSystemVersion;
  return '$os ($version)';
}

Future<List<String>> _pluginLines(AppDatabase db) async {
  try {
    final rows = await (db.select(
      db.plugins,
    )..orderBy([(t) => OrderingTerm.asc(t.name)])).get();
    if (rows.isEmpty) return const ['Plugins: none installed'];
    return [
      'Plugins (${rows.length}):',
      for (final p in rows)
        // The disabled marker matters: "the source doesn't work" is
        // sometimes just a source the user turned off and forgot.
        '  - ${p.name} ${p.version} [${p.language}]'
            '${p.enabled ? '' : ' (disabled)'}',
    ];
  } catch (e) {
    // The block is for triage — a failure to read one section must not
    // cost the user the rest of it.
    return ['Plugins: unavailable ($e)'];
  }
}
