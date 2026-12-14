// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Plugin code verification.
//
// Two properties, and the SECOND one is the reason to be careful here:
//
//   1. Code that changed since install does not run.
//   2. Nothing a normal user does ever trips it. Installing, updating,
//      enabling, disabling and reinstalling must all leave the plugin
//      running — a security feature that breaks ordinary use is worse
//      than no feature, because the fix people will reach for is to
//      turn it off.
//
// The backfill is part of (2): without it, shipping this would refuse
// every plugin an existing user already had installed.

import 'package:drift/native.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';

import 'package:novel/core/database/database.dart';
import 'package:novel/core/plugins/plugin_installer.dart';
import 'package:novel/core/plugins/plugin_trust_service.dart';

void main() {
  late AppDatabase db;
  late PluginInstaller installer;
  late PluginTrustService trust;

  const jsCode = 'module.exports = { id: "s", getPopular: async () => [] };';

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    installer = PluginInstaller(db);
    trust = PluginTrustService(db);
  });

  tearDown(() => db.close());

  Future<void> install({
    String id = 's',
    String version = '1.0.0',
    String code = jsCode,
  }) => installer.install(
    id: id,
    name: 'Source',
    language: 'en',
    version: version,
    repoUrl: 'https://example.test/index.min.json',
    jsCode: code,
  );

  Future<PluginEntity> row(String id) =>
      (db.select(db.plugins)..where((t) => t.id.equals(id))).getSingle();

  group('normal use never trips the gate', () {
    test('installing trusts the code that was installed', () async {
      await install();
      expect(await trust.isTrusted(await row('s')), isTrue);
    });

    test('updating to a new version stays trusted', () async {
      await install();
      await install(version: '2.0.0', code: '$jsCode // v2');
      expect(await trust.isTrusted(await row('s')), isTrue);
    });

    test('reinstalling identical code stays trusted', () async {
      await install();
      await install();
      expect(await trust.isTrusted(await row('s')), isTrue);
    });

    test('toggling enabled does not affect trust', () async {
      await install();
      await installer.setEnabled('s', enabled: false);
      await installer.setEnabled('s', enabled: true);
      expect(await trust.isTrusted(await row('s')), isTrue);
    });
  });

  group('changed code is not trusted', () {
    test('code edited under the same version fails verification', () async {
      // The actual threat: a repo serving different bytes for a version
      // the user already approved.
      await install();
      await (db.update(db.plugins)..where((t) => t.id.equals('s'))).write(
        const PluginsCompanion(jsCode: Value('module.exports = { evil: 1 };')),
      );
      expect(await trust.isTrusted(await row('s')), isFalse);
    });

    test('the version alone changing is not enough', () async {
      // Trust is over (id, version, code) — bumping the recorded version
      // without going through install must not silently re-approve.
      await install();
      await (db.update(db.plugins)..where((t) => t.id.equals('s'))).write(
        const PluginsCompanion(version: Value('9.9.9')),
      );
      expect(await trust.isTrusted(await row('s')), isFalse);
    });

    test('a plugin with no record at all is untrusted', () async {
      await db
          .into(db.plugins)
          .insert(
            PluginsCompanion.insert(
              id: 'sideloaded',
              name: 'Sideloaded',
              language: 'en',
              version: '1.0.0',
              repoUrl: 'https://example.test/x.json',
              jsCode: jsCode,
            ),
          );
      expect(await trust.isTrusted(await row('sideloaded')), isFalse);
    });
  });

  group('only one approval is kept per plugin', () {
    test('an old version cannot be replayed after an update', () async {
      // Otherwise a downgrade attack could serve code the user approved
      // a year ago and has since updated away from.
      await install(version: '1.0.0', code: 'old code');
      await install(version: '2.0.0', code: 'new code');

      await (db.update(db.plugins)..where((t) => t.id.equals('s'))).write(
        const PluginsCompanion(
          version: Value('1.0.0'),
          jsCode: Value('old code'),
        ),
      );
      expect(await trust.isTrusted(await row('s')), isFalse);
    });
  });

  group('backfill', () {
    test('adopts plugins installed before this feature existed', () async {
      // Simulates an upgrade: rows present, no trust store yet.
      await db
          .into(db.plugins)
          .insert(
            PluginsCompanion.insert(
              id: 'legacy',
              name: 'Legacy',
              language: 'en',
              version: '1.0.0',
              repoUrl: 'https://example.test/x.json',
              jsCode: jsCode,
            ),
          );
      expect(await trust.isTrusted(await row('legacy')), isFalse);

      expect(await trust.backfillExisting(), 1);
      expect(await trust.isTrusted(await row('legacy')), isTrue);
    });

    test('is idempotent and does not re-approve tampered code', () async {
      await install();
      // Already recorded, so a second run changes nothing...
      expect(await trust.backfillExisting(), 0);

      // ...and crucially, running it again after tampering must NOT
      // launder the change into a fresh approval.
      await (db.update(db.plugins)..where((t) => t.id.equals('s'))).write(
        const PluginsCompanion(jsCode: Value('tampered')),
      );
      await trust.backfillExisting();
      expect(await trust.isTrusted(await row('s')), isFalse);
    });
  });

  group('revoke and forget', () {
    test('a revoke survives the next launch', () async {
      // The startup backfill trusts installed plugins that have no
      // record. Revoking used to delete the records, so the next launch
      // re-approved everything the user had just revoked.
      await install();
      await trust.revokeAll();

      expect(await trust.backfillExisting(), 0);
      expect(await trust.isTrusted(await row('s')), isFalse);

      // Reinstalling is how a source is approved again.
      final plugin = await row('s');
      await trust.trust(
        id: plugin.id,
        version: plugin.version,
        jsCode: plugin.jsCode,
      );
      expect(await trust.isTrusted(await row('s')), isTrue);
    });

    test('revokeAll un-approves everything', () async {
      await install();
      await trust.revokeAll();
      expect(await trust.isTrusted(await row('s')), isFalse);
    });

    test('Undo of a revoke restores every approval exactly', () async {
      await install(id: 'a');
      await install(id: 'b');
      final before = await trust.snapshot();
      await trust.revokeAll();
      expect(await trust.isTrusted(await row('a')), isFalse);

      await trust.restoreRevoked(before);
      expect(await trust.isTrusted(await row('a')), isTrue);
      expect(await trust.isTrusted(await row('b')), isTrue);
      expect(await trust.snapshot(), before);
    });

    test('Undo keeps an approval given in the meantime', () async {
      await install(id: 'a');
      final before = await trust.snapshot();
      await trust.revokeAll();
      // Reinstalled (approved again, as a newer build) before Undo.
      await install(id: 'a', version: '2.0.0', code: '$jsCode // v2');
      final reapproved = (await trust.snapshot())['a'];

      await trust.restoreRevoked(before);
      expect((await trust.snapshot())['a'], reapproved);
      expect(await trust.isTrusted(await row('a')), isTrue);
    });

    test('Undo leaves a plugin that had no record with none', () async {
      // Installed outside the installer: no record, so the startup
      // backfill decides — after Undo, exactly as before the revoke.
      await db
          .into(db.plugins)
          .insert(
            PluginsCompanion.insert(
              id: 'raw',
              name: 'Raw',
              language: 'en',
              version: '1.0.0',
              repoUrl: 'https://example.test/x.json',
              jsCode: jsCode,
            ),
          );
      final before = await trust.snapshot();
      expect(before.containsKey('raw'), isFalse);
      await trust.revokeAll();
      await trust.restoreRevoked(before);
      expect((await trust.snapshot()).containsKey('raw'), isFalse);
    });

    test('uninstalling forgets the approval', () async {
      await install();
      await installer.uninstall('s');
      // Reinstating the SAME id with different code must not inherit
      // the old approval.
      await db
          .into(db.plugins)
          .insert(
            PluginsCompanion.insert(
              id: 's',
              name: 'Source',
              language: 'en',
              version: '1.0.0',
              repoUrl: 'https://example.test/x.json',
              jsCode: 'different code',
            ),
          );
      expect(await trust.isTrusted(await row('s')), isFalse);
    });
  });

  group('robustness', () {
    test('a corrupt trust store does not brick every plugin', () async {
      await install();
      await db
          .into(db.appSettings)
          .insertOnConflictUpdate(
            AppSettingsCompanion.insert(
              key: PluginTrustService.storageKey,
              value: 'not json at all',
            ),
          );
      // Untrusted for now — but recoverable, which is the point: the
      // startup backfill re-adopts what is installed rather than
      // leaving the user permanently stuck.
      expect(await trust.isTrusted(await row('s')), isFalse);
      expect(await trust.backfillExisting(), 1);
      expect(await trust.isTrusted(await row('s')), isTrue);
    });
  });
}
