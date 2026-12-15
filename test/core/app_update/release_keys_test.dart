// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:novel/core/app_update/release_keys.dart';

void main() {
  test('every trusted key is a 32-byte Ed25519 public key, none twice', () {
    for (final key in releasePublicKeys) {
      expect(base64Decode(key), hasLength(32), reason: key);
    }
    expect(releasePublicKeys.toSet(), hasLength(releasePublicKeys.length));
  });

  test('a release build trusts exactly the listed keys', () {
    // No --dart-define test keys in `flutter test`.
    expect(trustedReleaseKeys(), releasePublicKeys);
  });

  test('a main and a backup key, so losing the main key isn\'t fatal', () {
    expect(releasePublicKeys, hasLength(2));
  });
}
