// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// PluginInstaller — DB lifecycle + sha256 tamper rejection.

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:novel/core/database/database.dart';
import 'package:novel/core/plugins/plugin_installer.dart';

void main() {
  late AppDatabase db;
  late PluginInstaller installer;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    installer = PluginInstaller(db);
  });
  tearDown(() => db.close());

  Future<void> install({
    String id = 'p1',
    String name = 'Plugin One',
    String language = 'en',
    String version = '1.0.0',
    String jsCode = 'module.exports = {};',
    String? expectedSha256,
    bool isNsfw = false,
  }) {
    return installer.install(
      id: id,
      name: name,
      language: language,
      version: version,
      repoUrl: 'https://repo.test/index.min.json',
      jsCode: jsCode,
      expectedSha256: expectedSha256,
      isNsfw: isNsfw,
    );
  }

  test('install → get round-trips the plugin', () async {
    await install();
    final p = await installer.get('p1');
    expect(p, isNotNull);
    expect(p!.name, 'Plugin One');
    expect(p.version, '1.0.0');
    expect(p.enabled, isTrue, reason: 'installs enabled by default');
  });

  test('install with the correct checksum succeeds', () async {
    const code = 'module.exports = { id: "x" };';
    final sum = PluginInstaller.computeChecksum(code);
    await install(jsCode: code, expectedSha256: sum);
    expect(await installer.get('p1'), isNotNull);
  });

  test(
    'install with an UPPERCASE checksum still succeeds (case-insensitive)',
    () async {
      const code = 'module.exports = {};';
      final sum = PluginInstaller.computeChecksum(code).toUpperCase();
      await install(jsCode: code, expectedSha256: sum);
      expect(await installer.get('p1'), isNotNull);
    },
  );

  test('install with a wrong checksum throws + persists nothing', () async {
    await expectLater(
      install(jsCode: 'real code', expectedSha256: 'deadbeef'),
      throwsA(isA<PluginChecksumException>()),
    );
    expect(await installer.get('p1'), isNull);
  });

  test('install replaces on conflicting id (repo owns the row)', () async {
    await install(version: '1.0.0', name: 'Old');
    await install(version: '2.0.0', name: 'New');
    final p = await installer.get('p1');
    expect(p!.version, '2.0.0');
    expect(p.name, 'New');
    // Exactly one row — replaced, not duplicated.
    final all = await db.select(db.plugins).get();
    expect(all.length, 1);
  });

  test('uninstall removes the row', () async {
    await install();
    await installer.uninstall('p1');
    expect(await installer.get('p1'), isNull);
  });

  test('setEnabled toggles the soft-disable flag', () async {
    await install();
    await installer.setEnabled('p1', enabled: false);
    expect((await installer.get('p1'))!.enabled, isFalse);
    await installer.setEnabled('p1', enabled: true);
    expect((await installer.get('p1'))!.enabled, isTrue);
  });

  test('watchAll sorts by (language, name)', () async {
    await install(id: 'b', name: 'Beta', language: 'en');
    await install(id: 'a', name: 'Alpha', language: 'en');
    await install(id: 'z', name: 'Zed', language: 'ar');
    final first = await installer.watchAll().first;
    expect(
      first.map((p) => p.id).toList(),
      ['z', 'a', 'b'],
      reason: 'ar before en; within en, Alpha before Beta',
    );
  });

  test('watchAll(enabledOnly) skips disabled plugins', () async {
    await install(id: 'on', name: 'On');
    await install(id: 'off', name: 'Off');
    await installer.setEnabled('off', enabled: false);
    final visible = await installer.watchAll(enabledOnly: true).first;
    expect(visible.map((p) => p.id), ['on']);
  });
}
