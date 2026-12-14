// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Plugin install / update / uninstall — DB-side lifecycle of a plugin.
// Invocation (running plugin methods) lives in `plugin_service.dart`.

import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart';

import '../database/database.dart';
import 'plugin_trust_service.dart';

/// Thrown when the supplied JS code doesn't match the expected sha256
/// checksum from the repo's `index.min.json`. Aborts the install — we
/// never persist a plugin whose code has been tampered with.
class PluginChecksumException implements Exception {
  PluginChecksumException({required this.expected, required this.actual});
  final String expected;
  final String actual;

  @override
  String toString() =>
      'PluginChecksumException: expected sha256:$expected, got sha256:$actual';
}

/// DB-facing plugin lifecycle. Stateless — every method is an explicit
/// transaction against the `plugins` table.
class PluginInstaller {
  PluginInstaller(this._db);

  final AppDatabase _db;

  /// Installs (or replaces, if same id exists) a plugin. If
  /// [expectedSha256] is provided, the install aborts unless the sha256
  /// of [jsCode] (UTF-8) matches.
  ///
  /// Note: replacing on conflict is correct because plugin entities have
  /// no user-modifiable state — code + metadata are wholly owned by the
  /// repo author.
  Future<void> install({
    required String id,
    required String name,
    required String language,
    required String version,
    required String repoUrl,
    required String jsCode,
    String? expectedSha256,
    String? iconPath,
    bool isNsfw = false,
  }) async {
    if (expectedSha256 != null) {
      final actual = sha256.convert(utf8.encode(jsCode)).toString();
      // Compare case-insensitively: our digest is lowercase hex, but a
      // hand-written manifest checksum may be uppercase (sha256sum,
      // certutil, many CI tools emit uppercase). A case-sensitive compare
      // would reject a legitimate, untampered plugin.
      if (actual.toLowerCase() != expectedSha256.toLowerCase()) {
        throw PluginChecksumException(expected: expectedSha256, actual: actual);
      }
    }

    await _db
        .into(_db.plugins)
        .insertOnConflictUpdate(
          PluginsCompanion.insert(
            id: id,
            name: name,
            language: language,
            version: version,
            repoUrl: repoUrl,
            jsCode: jsCode,
            iconPath: Value(iconPath),
            isNsfw: Value(isNsfw),
            installedAt: Value(DateTime.now()),
          ),
        );

    // Installing IS the act of approving this code — the user tapped
    // Install or Update — so trust is recorded here rather than through
    // a second prompt. What the gate then catches is the stored code
    // changing WITHOUT one of those actions.
    await PluginTrustService(
      _db,
    ).trust(id: id, version: version, jsCode: jsCode);
  }

  /// Removes a plugin from the DB. Library novels added via this plugin
  /// are NOT removed — they become read-only (the user keeps their
  /// data).
  Future<void> uninstall(String id) async {
    await (_db.delete(_db.plugins)..where((t) => t.id.equals(id))).go();
    // Don't leave trust records for plugins that no longer exist —
    // otherwise a reinstall of a DIFFERENT build under the same id would
    // silently inherit the old approval.
    await PluginTrustService(_db).forget(id);
  }

  /// Soft enable/disable. Disabled plugins stay installed but are
  /// hidden from Browse/Search and skipped by background updates.
  Future<void> setEnabled(String id, {required bool enabled}) async {
    await (_db.update(_db.plugins)..where((t) => t.id.equals(id))).write(
      PluginsCompanion(enabled: Value(enabled)),
    );
  }

  /// Reads one plugin by id, or null if absent.
  Future<PluginEntity?> get(String id) {
    return (_db.select(_db.plugins)
          ..where((t) => t.id.equals(id))
          ..limit(1))
        .getSingleOrNull();
  }

  /// Stream of all installed plugins. If [enabledOnly] is true, skips
  /// disabled rows. **Sorted by `language` then `name`** so the UI can
  /// trivially insert language headers when consecutive rows differ.
  Stream<List<PluginEntity>> watchAll({bool enabledOnly = false}) {
    final query = _db.select(_db.plugins);
    if (enabledOnly) {
      query.where((t) => t.enabled.equals(true));
    }
    query.orderBy([
      (t) => OrderingTerm.asc(t.language),
      (t) => OrderingTerm.asc(t.name),
    ]);
    return query.watch();
  }

  /// Computes the sha256 of [jsCode] in the same form used by
  /// `index.min.json` (`"sha256:abc123…"` — no prefix here, just the
  /// hex digest). Useful for tools that build manifests.
  static String computeChecksum(String jsCode) {
    return sha256.convert(utf8.encode(jsCode)).toString();
  }
}
