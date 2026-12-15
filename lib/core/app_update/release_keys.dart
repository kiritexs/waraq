// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

/// The public keys (base64 Ed25519) whose signatures Waraq trusts on a
/// release: a main key and a backup. The private halves never leave the
/// owner's computers (docs/RELEASING.md, "Signing keys"). Releases are signed
/// with the main key; the backup takes over if the main is lost. Removing a
/// key here stops trusting it only in the versions after.
const releasePublicKeys = <String>[
  // Main, 2026-12-15.
  'ETrbMuyqUn9ci/w+IxyRWSsfTPhbYlDYhIYErMWTb1I=',
  // Backup, 2026-12-15.
  'jCDZ50W1CionA6xdC0cFEPX/pzgTUjKg26QvtIl11EA=',
];

/// Extra keys for a test build, comma-separated, from
/// `--dart-define=WARAQ_UPDATE_TEST_KEYS=...`; empty in a release build.
const _testKeys = String.fromEnvironment('WARAQ_UPDATE_TEST_KEYS');

/// Every key this build trusts.
List<String> trustedReleaseKeys() => [
  ...releasePublicKeys,
  for (final k in _testKeys.split(',')) ?(k.trim().isEmpty ? null : k.trim()),
];
