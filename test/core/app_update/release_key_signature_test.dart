// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// The public keys in the build really are the owner's: a small file signed
// once on the owner's PC with each private key (docs/RELEASING.md), checked here
// with the keys from release_keys.dart. A typo in a key, or the wrong key
// pasted in, fails this test instead of every update.

import 'dart:io';

import 'package:app_self_update/app_self_update.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:novel/core/app_update/release_keys.dart';

void main() {
  const dir = 'test/fixtures/release_keys';
  final bytes = File('$dir/key-check.txt').readAsBytesSync();

  Future<bool> verifies(String manifest, String key) async {
    final parsed = ReleaseManifest.parse(
      File('$dir/$manifest').readAsStringSync(),
    );
    final entry = parsed!.files['windows-x64']!;
    expect(entry.size, bytes.length);
    final file = UpdateFile(
      target: 'windows-x64',
      name: entry.name,
      url: Uri.parse('https://example.invalid/${entry.name}'),
      sha256: entry.sha256,
      size: entry.size,
      signature: entry.signature,
    );
    return Ed25519Verifier.forApp('waraq', publicKeys: [key]).verify(
      UpdateRelease(version: '0.1.0', files: {'windows-x64': file}),
      file,
    );
  }

  final [mainKey, backupKey] = releasePublicKeys;
  final signed =
      File('$dir/release-main.json').existsSync() &&
      File('$dir/release-backup.json').existsSync();
  const notYet =
      'signed fixtures not made yet (docs/RELEASING.md, "Key check")';

  test(
    'the main key in the build verifies the main key\'s signature',
    () async {
      expect(await verifies('release-main.json', mainKey), isTrue);
      expect(await verifies('release-main.json', backupKey), isFalse);
    },
    skip: signed ? false : notYet,
  );

  test('the backup key verifies the backup\'s signature', () async {
    expect(await verifies('release-backup.json', backupKey), isTrue);
    expect(await verifies('release-backup.json', mainKey), isFalse);
  }, skip: signed ? false : notYet);
}
