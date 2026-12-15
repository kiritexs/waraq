// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Phase 5b tests — per-plugin settings.
//
// Covers the Drift-side service (PluginSettingsService) and the
// pure-Dart parts of the schema module (parseSettingsSchema +
// SettingSchema.fromJson). The JS-side extractor (extractSettingsSchema)
// instantiates a flutter_qjs runtime backed by native bindings that
// aren't available in `flutter test`; a real plugin run, settings
// included, is integration_test/plugin_pipeline_test.dart.

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:novel/core/database/database.dart';
import 'package:novel/core/plugins/plugin_installer.dart';
import 'package:novel/core/plugins/plugin_settings_schema.dart';
import 'package:novel/core/plugins/plugin_settings_service.dart';

({AppDatabase db, PluginSettingsService service}) _makeService() {
  final db = AppDatabase.forTesting(NativeDatabase.memory());
  return (db: db, service: PluginSettingsService(db));
}

/// Inserts a stub plugin row so FK-bound settings inserts don't fail.
Future<void> _seedPlugin(AppDatabase db, String id) async {
  await PluginInstaller(db).install(
    id: id,
    name: 'Stub $id',
    language: 'en',
    version: '1.0.0',
    repoUrl: 'https://example.test/$id',
    jsCode: '/* stub */',
  );
}

void main() {
  group('PluginSettingsService', () {
    test('getMany returns empty when nothing is persisted', () async {
      final s = _makeService();
      await _seedPlugin(s.db, 'p1');
      expect(await s.service.getMany('p1'), isEmpty);
      await s.db.close();
    });

    test('setMany persists every entry and getMany reads them back', () async {
      final s = _makeService();
      await _seedPlugin(s.db, 'p1');
      await s.service.setMany('p1', {
        'mirror': 'eu',
        'show_drafts': 'true',
        'min_chapters': '3',
      });
      expect(await s.service.getMany('p1'), {
        'mirror': 'eu',
        'show_drafts': 'true',
        'min_chapters': '3',
      });
      await s.db.close();
    });

    test(
      'setMany replaces the entire set — keys missing from the new map are deleted',
      () async {
        final s = _makeService();
        await _seedPlugin(s.db, 'p1');
        await s.service.setMany('p1', {'a': '1', 'b': '2', 'c': '3'});
        await s.service.setMany('p1', {'a': '9'});
        expect(await s.service.getMany('p1'), {'a': '9'});
        await s.db.close();
      },
    );

    test(
      'setOne upserts — second write updates rather than duplicates',
      () async {
        final s = _makeService();
        await _seedPlugin(s.db, 'p1');
        await s.service.setOne('p1', 'mirror', 'main');
        await s.service.setOne('p1', 'mirror', 'eu');
        final rows = await s.db.select(s.db.pluginSettings).get();
        expect(rows.length, 1);
        expect(rows.first.value, 'eu');
        await s.db.close();
      },
    );

    test(
      'clear removes only the target plugin\'s rows; siblings survive',
      () async {
        final s = _makeService();
        await _seedPlugin(s.db, 'p1');
        await _seedPlugin(s.db, 'p2');
        await s.service.setMany('p1', {'a': '1'});
        await s.service.setMany('p2', {'b': '2'});

        await s.service.clear('p1');
        expect(await s.service.getMany('p1'), isEmpty);
        expect(await s.service.getMany('p2'), {'b': '2'});
        await s.db.close();
      },
    );

    test('uninstalling a plugin cascades and sweeps its settings', () async {
      final s = _makeService();
      final installer = PluginInstaller(s.db);
      await _seedPlugin(s.db, 'p1');
      await s.service.setMany('p1', {'a': '1', 'b': '2'});

      await installer.uninstall('p1');

      final rows = await s.db.select(s.db.pluginSettings).get();
      expect(rows, isEmpty);
      await s.db.close();
    });
  });

  group('parseSettingsSchema + SettingSchema.fromJson', () {
    test('null or empty list yields no schema entries', () {
      expect(parseSettingsSchema(null), isEmpty);
      expect(parseSettingsSchema(const []), isEmpty);
    });

    test('entries without a string `key` are dropped', () {
      final schema = parseSettingsSchema([
        {'key': 'ok', 'type': 'text', 'default': ''},
        {'label': 'missing key'},
        {'key': 42, 'type': 'text'},
        {'key': 'also_ok', 'type': 'boolean', 'default': true},
      ]);
      expect(schema.map((s) => s.key).toList(), ['ok', 'also_ok']);
    });

    test('unknown type falls back to text', () {
      final schema = parseSettingsSchema([
        {'key': 'k', 'type': 'magic', 'default': 'x'},
      ]);
      expect(schema.single.type, SettingType.text);
    });

    test('label falls back to key when missing', () {
      final schema = parseSettingsSchema([
        {'key': 'mirror', 'type': 'text'},
      ]);
      expect(schema.single.label, 'mirror');
    });

    test('boolean default coerces to "true"/"false" strings', () {
      final schema = parseSettingsSchema([
        {'key': 'a', 'type': 'boolean', 'default': true},
        {'key': 'b', 'type': 'boolean', 'default': false},
        {'key': 'c', 'type': 'boolean'},
      ]);
      expect(schema[0].defaultValue, 'true');
      expect(schema[1].defaultValue, 'false');
      // Missing default → coerce to 'false' for booleans.
      expect(schema[2].defaultValue, 'false');
    });

    test('integer default coerces to a decimal string', () {
      final schema = parseSettingsSchema([
        {'key': 'a', 'type': 'integer', 'default': 7},
        {'key': 'b', 'type': 'integer'},
      ]);
      expect(schema[0].defaultValue, '7');
      // Missing default → coerce to '0' for integers.
      expect(schema[1].defaultValue, '0');
    });

    test('integer min/max are preserved', () {
      final schema = parseSettingsSchema([
        {'key': 'a', 'type': 'integer', 'default': 1, 'min': 0, 'max': 10},
      ]);
      expect(schema.single.min, 0);
      expect(schema.single.max, 10);
    });

    test('select options are parsed; missing labels fall back to value', () {
      final schema = parseSettingsSchema([
        {
          'key': 'mirror',
          'type': 'select',
          'default': 'main',
          'options': [
            {'value': 'main', 'label': 'Main'},
            {'value': 'eu'},
          ],
        },
      ]);
      final opts = schema.single.options!;
      expect(opts.length, 2);
      expect(opts[0].value, 'main');
      expect(opts[0].label, 'Main');
      expect(opts[1].value, 'eu');
      expect(opts[1].label, 'eu');
    });

    test('non-select types do not carry an options list', () {
      final schema = parseSettingsSchema([
        {
          'key': 'a',
          'type': 'text',
          // Bogus — text fields don't surface options.
          'options': [
            {'value': 'x', 'label': 'X'},
          ],
        },
      ]);
      expect(schema.single.options, isNull);
    });
  });
}
