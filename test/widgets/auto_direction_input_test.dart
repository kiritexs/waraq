// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

import 'package:flutter/widgets.dart' show TextDirection;
import 'package:flutter_test/flutter_test.dart';

import 'package:novel/widgets/auto_direction_input.dart';

void main() {
  group('textDirectionOf', () {
    test('empty or blank → null (inherit ambient direction)', () {
      expect(textDirectionOf(''), isNull);
      expect(textDirectionOf('   '), isNull);
    });

    test('Arabic text → RTL', () {
      expect(textDirectionOf('رواية'), TextDirection.rtl);
      expect(textDirectionOf('البحث عن رواية'), TextDirection.rtl);
    });

    test('Latin text → LTR', () {
      expect(textDirectionOf('novel'), TextDirection.ltr);
      expect(textDirectionOf('The Great Novel'), TextDirection.ltr);
    });

    test('leading digits before Arabic still → RTL', () {
      expect(textDirectionOf('123 رواية'), TextDirection.rtl);
    });
  });
}
