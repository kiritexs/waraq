// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Per-plugin settings service — Phase 5b.
//
// CRUD against the `plugin_settings` Drift table. Values are stored as
// strings — `SettingSchema.type` tells callers how to parse on read.
// The composite `(plugin_id, key)` PK + cascading FK from `plugins`
// means uninstalling a plugin sweeps its settings automatically (no
// orphan rows to clean up).

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../database/database.dart';
import '../database/database_provider.dart';
import 'plugin_providers.dart';
import 'plugin_settings_schema.dart';

class PluginSettingsService {
  PluginSettingsService(this._db);

  final AppDatabase _db;

  /// Returns every persisted `(key → value)` for the plugin as a
  /// plain map. Defaults from the plugin's schema are NOT mixed in —
  /// callers should layer schema defaults on top when displaying or
  /// invoking. The `PluginService` does that during invocation prep.
  Future<Map<String, String>> getMany(String pluginId) async {
    final rows = await (_db.select(
      _db.pluginSettings,
    )..where((t) => t.pluginId.equals(pluginId))).get();
    return {for (final r in rows) r.key: r.value};
  }

  /// Replaces all persisted values for the plugin with [values] —
  /// transactional: deletes any keys not in the map, then upserts each
  /// entry. Use this from the settings sheet's Save button.
  Future<void> setMany(String pluginId, Map<String, String> values) async {
    await _db.transaction(() async {
      await (_db.delete(
        _db.pluginSettings,
      )..where((t) => t.pluginId.equals(pluginId))).go();
      for (final entry in values.entries) {
        await _db
            .into(_db.pluginSettings)
            .insert(
              PluginSettingsCompanion.insert(
                pluginId: pluginId,
                key: entry.key,
                value: entry.value,
              ),
            );
      }
    });
  }

  /// Upserts a single `(key → value)` for the plugin — used by the
  /// `app.settings.set` host API path so plugins can mutate one key
  /// at a time without round-tripping the entire schema.
  Future<void> setOne(String pluginId, String key, String value) async {
    await _db
        .into(_db.pluginSettings)
        .insert(
          PluginSettingsCompanion.insert(
            pluginId: pluginId,
            key: key,
            value: value,
          ),
          onConflict: DoUpdate(
            (_) => PluginSettingsCompanion(value: Value(value)),
            target: [_db.pluginSettings.pluginId, _db.pluginSettings.key],
          ),
        );
  }

  /// Deletes every persisted setting for the plugin — used by the
  /// settings sheet's "Reset to defaults" action. (The plugin's
  /// declared defaults are restored implicitly because `getMany` will
  /// now return empty and the UI/`PluginService` fall back to schema
  /// defaults.)
  Future<void> clear(String pluginId) async {
    await (_db.delete(
      _db.pluginSettings,
    )..where((t) => t.pluginId.equals(pluginId))).go();
  }
}

final pluginSettingsServiceProvider = Provider<PluginSettingsService>((ref) {
  final db = ref.watch(databaseProvider);
  return PluginSettingsService(db);
});

/// Extracts (and caches per pluginId) the plugin's declared
/// `settings: [...]` schema by running its JS code in a sandboxed
/// runtime. UI surfaces use this to decide whether to show the
/// Settings menu item on the row — empty schema = hide.
///
/// Cached automatically by Riverpod for the lifetime of the family
/// instance; invalidated when the user reinstalls or uninstalls a
/// plugin (which changes the underlying `plugins` row, but since this
/// provider doesn't watch the row itself, an explicit
/// `ref.invalidate` is needed on plugin lifecycle events if up-to-the-
/// second freshness is required. For MVP the cache is good enough.)
final pluginSettingsSchemaProvider =
    FutureProvider.family<List<SettingSchema>, String>((ref, pluginId) async {
      final installer = ref.watch(pluginInstallerProvider);
      final plugin = await installer.get(pluginId);
      if (plugin == null) return const [];
      // `extractSettingsSchema` swallows JS errors and returns [] so we
      // don't need to handle exceptions here.
      return extractSettingsSchema(plugin.jsCode);
    });
