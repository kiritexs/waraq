// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

import 'package:flutter_test/flutter_test.dart';
import 'package:novel/core/utils/format_bytes.dart';

void main() {
  test('picks the unit and keeps one decimal only below 10', () {
    expect(formatBytes(512), '512 B');
    expect(formatBytes(180 * 1024), '180 KB');
    expect(formatBytes((3.24 * 1024 * 1024).round()), '3.2 MB');
    expect(formatBytes(46 * 1024 * 1024), '46 MB');
    expect(formatBytes(2 * 1024 * 1024 * 1024), '2 GB');
  });
}
