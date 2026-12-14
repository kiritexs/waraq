// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:novel/core/licenses/app_licenses.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the licence page gets Mihon with the full Apache text, QuickJS and '
      'the Public Suffix List', () async {
    registerAppLicenses();
    final entries = await LicenseRegistry.licenses.toList();
    String textOf(String package) {
      final entry = entries.firstWhere((e) => e.packages.contains(package));
      return entry.paragraphs.map((p) => p.text).join('\n');
    }

    final mihon = textOf('Mihon');
    expect(mihon, contains('Copyright \u00a9 2015 Javier Tom\u00e1s'));
    expect(mihon, contains('Copyright \u00a9 2024 Mihon Open Source Project'));
    expect(mihon, contains('END OF TERMS AND CONDITIONS'));
    expect(textOf('QuickJS'), contains('Fabrice Bellard'));
    expect(textOf('Public Suffix List'), contains('mozilla.org/MPL/2.0'));
  });
}
