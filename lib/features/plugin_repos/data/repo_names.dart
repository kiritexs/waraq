// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Per-language repository names.
//
// A repository can name itself per app language:
//
//   "repo": {"name": "Hibr", "names": {"ar": "حبر"}}
//
// shows the Arabic name in the Arabic UI and "Hibr" everywhere else. `name`
// stays a plain string: it is the fallback, what app builds from before this
// read, and all a repository with one name ever needs. `names` is optional;
// its keys are language codes, as in a plugin's `language` field.
//
// One place for the rules, because the same map travels through the
// manifest, the database, backups and three screens.

import 'dart:convert';

import '../../../core/database/database.dart';

/// Reads a `names` value — from a manifest or a backup — as language code →
/// name. Anything that is not a map, and any entry that is not a non-empty
/// string, is ignored: a malformed optional field must not stop a
/// repository from loading.
Map<String, String> parseRepoNames(Object? raw) {
  if (raw is! Map) return const {};
  final names = <String, String>{};
  raw.forEach((key, value) {
    if (key is! String || value is! String) return;
    final code = key.trim().toLowerCase();
    final name = value.trim();
    if (code.isEmpty || name.isEmpty) return;
    names[code] = name;
  });
  return names;
}

/// The stored form, in `plugin_repos.localized_names`; null when there are
/// none, so a repository without per-language names stores nothing.
String? encodeRepoNames(Map<String, String> names) =>
    names.isEmpty ? null : jsonEncode(names);

/// Reverse of [encodeRepoNames]. A value that does not decode reads as no
/// names, and the default name is shown.
Map<String, String> decodeRepoNames(String? stored) {
  if (stored == null || stored.isEmpty) return const {};
  try {
    return parseRepoNames(jsonDecode(stored));
  } on FormatException {
    return const {};
  }
}

/// The repository's name for [languageCode] when it gave one, else [name].
String repoDisplayName({
  required String name,
  required Map<String, String> names,
  required String languageCode,
}) => names[languageCode.toLowerCase()] ?? name;

extension PluginRepoDisplayName on PluginRepoEntity {
  /// This repository's name in [languageCode] when it gave one, else its
  /// default name — null when it has neither (an empty name counts as
  /// none), so callers fall back to the URL.
  String? displayNameIn(String languageCode) {
    final shown =
        decodeRepoNames(localizedNames)[languageCode.toLowerCase()] ?? name;
    return (shown == null || shown.isEmpty) ? null : shown;
  }
}
