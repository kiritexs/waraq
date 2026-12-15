// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:novel/core/licenses/app_licenses.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the license page gets QuickJS and '
      'the Public Suffix List', () async {
    registerAppLicenses();
    final entries = await LicenseRegistry.licenses.toList();
    String textOf(String package) {
      final entry = entries.firstWhere((e) => e.packages.contains(package));
      return entry.paragraphs.map((p) => p.text).join('\n');
    }

    expect(textOf('QuickJS'), contains('Fabrice Bellard'));
    expect(textOf('Public Suffix List'), contains('mozilla.org/MPL/2.0'));
    // No code from other apps is bundled any more.
    expect(entries.where((e) => e.packages.contains('Mihon')), isEmpty);
  });
}
