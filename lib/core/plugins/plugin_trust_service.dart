// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Refuses to execute plugin code the user never agreed to run.
//
// THE THREAT
// ----------
// Plugins are arbitrary JavaScript fetched from a URL the user pasted.
// We already sha256 the code against the repo manifest AT INSTALL TIME,
// which catches a corrupted download — but nothing re-checked it
// afterwards. So a repo that later serves different bytes under the same
// version, or anything that edits the stored code, executes unprompted.
//
// THE MODEL
// ---------
// Mihon keys trust on `package:versionCode:signature` and — the part
// that matters — REVOKES prior versions when a new one is trusted. Ours
// is the same idea with a hash standing in for the signature:
//
//     trust key = <pluginId>:<version>:<sha256 of the JS>
//
// Trust is granted at INSTALL and UPDATE, both of which are explicit
// user actions ("Install", "Update"). So in normal use this is
// invisible: no prompt, no extra step. It only fires when the stored
// code stops matching what was installed — which is precisely the case
// nobody asked for.
//
// Only ONE key is kept per plugin. Trusting a new version drops the old
// one, so a downgrade attack can't replay code the user trusted a year
// ago and has since updated away from.
//
// Trust lives in `app_settings` rather than its own table on purpose: it
// needs no migration, and it is small (one line per installed plugin).

import 'dart:convert';

import 'package:crypto/crypto.dart';

import '../database/database.dart';
import '../settings/app_settings_service.dart';

/// Thrown instead of running plugin code whose hash doesn't match what
/// the user installed.
class UntrustedPluginException implements Exception {
  const UntrustedPluginException(this.pluginId);

  final String pluginId;

  @override
  String toString() =>
      'UntrustedPluginException: the stored code for "$pluginId" does not '
      'match the version that was installed';
}

class PluginTrustService {
  PluginTrustService(this._db) : _settings = AppSettingsService(_db);

  final AppDatabase _db;
  final AppSettingsService _settings;

  /// `app_settings` key holding a JSON map of `pluginId -> trust key`.
  static const String storageKey = 'plugin_trusted_versions';

  /// Recorded in place of a trust key by [revokeAll]. It can never equal
  /// a real key (`id:version:hash`), so the plugin is untrusted — and
  /// because it is a record, [backfillExisting], which fills in only
  /// plugins with NO record, leaves it alone.
  static const String _revoked = '!revoked';

  /// The trust key for a specific plugin build.
  static String keyFor({
    required String id,
    required String version,
    required String jsCode,
  }) {
    final digest = sha256.convert(utf8.encode(jsCode)).toString();
    return '$id:$version:$digest';
  }

  Future<Map<String, String>> _read() async {
    try {
      final raw = await _settings.get(storageKey);
      if (raw == null || raw.isEmpty) return {};
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return {};
      return {
        for (final e in decoded.entries)
          if (e.key is String && e.value is String)
            e.key as String: e.value as String,
      };
    } catch (_) {
      // A corrupt store must not brick every plugin. Returning empty
      // means "nothing is trusted yet", which the backfill below repairs
      // on next launch rather than leaving the user stuck.
      return {};
    }
  }

  Future<void> _write(Map<String, String> map) =>
      _settings.set(storageKey, jsonEncode(map));

  /// Records this exact build as trusted, replacing any previous entry
  /// for the same plugin.
  Future<void> trust({
    required String id,
    required String version,
    required String jsCode,
  }) async {
    final map = await _read();
    map[id] = keyFor(id: id, version: version, jsCode: jsCode);
    await _write(map);
  }

  /// Whether [plugin]'s CURRENT stored code is what was trusted.
  Future<bool> isTrusted(PluginEntity plugin) async {
    final map = await _read();
    final recorded = map[plugin.id];
    if (recorded == null) return false;
    return recorded ==
        keyFor(id: plugin.id, version: plugin.version, jsCode: plugin.jsCode);
  }

  /// Forgets every trusted build. Every installed plugin then needs
  /// re-trusting — the "I think something got at my plugins" button.
  ///
  /// Marks each installed plugin revoked rather than deleting its
  /// record. Deleting was undone by the very next launch: the startup
  /// backfill trusts every installed plugin that has no record, so
  /// emptying the store quietly re-approved everything the user had just
  /// revoked. Reinstalling a plugin trusts it again, as before.
  Future<void> revokeAll() async {
    final plugins = await _db.select(_db.plugins).get();
    await _write({for (final p in plugins) p.id: _revoked});
  }

  /// Every record as it stands — taken before [revokeAll] so the revoke
  /// can be undone with [restoreRevoked].
  Future<Map<String, String>> snapshot() => _read();

  /// Undoes [revokeAll] with the [snapshot] taken before it. A plugin still
  /// marked revoked gets its old record back (or none, if it had none); one
  /// trusted again in the meantime — reinstalled — keeps its new record.
  Future<void> restoreRevoked(Map<String, String> snapshot) =>
      _db.transaction(() async {
        final map = await _read();
        for (final id in map.keys.toList()) {
          if (map[id] != _revoked) continue;
          final before = snapshot[id];
          if (before == null) {
            map.remove(id);
          } else {
            map[id] = before;
          }
        }
        await _write(map);
      });

  /// Trusts every currently-installed plugin that has no record yet.
  ///
  /// Called once at startup. Without it, enabling this feature would
  /// break every plugin an existing user already has installed — they
  /// chose to install them, so the honest baseline is "what is on disk
  /// right now is what you approved". From then on, changes are caught.
  Future<int> backfillExisting() async {
    final map = await _read();
    final plugins = await _db.select(_db.plugins).get();
    var added = 0;
    for (final p in plugins) {
      if (map.containsKey(p.id)) continue;
      map[p.id] = keyFor(id: p.id, version: p.version, jsCode: p.jsCode);
      added++;
    }
    if (added > 0) await _write(map);
    return added;
  }

  /// Drops the record for an uninstalled plugin so the store doesn't
  /// accumulate entries for things that no longer exist.
  Future<void> forget(String id) async {
    final map = await _read();
    if (map.remove(id) != null) await _write(map);
  }
}
