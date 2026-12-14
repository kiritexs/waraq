// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

import 'package:flutter_test/flutter_test.dart';
import 'package:novel/core/utils/search_normalize.dart';

void main() {
  group('normalizeForSearch', () {
    test('lowercases Latin text', () {
      expect(normalizeForSearch('Hello World'), 'hello world');
    });

    test('strips Arabic diacritics (tashkeel)', () {
      // Fully-voweled and bare spellings fold to the same key.
      expect(normalizeForSearch('رِوَايَة'), normalizeForSearch('رواية'));
    });

    test('unifies alef forms (أ إ آ ٱ → ا)', () {
      expect(normalizeForSearch('أحمد'), normalizeForSearch('احمد'));
      expect(normalizeForSearch('إسلام'), normalizeForSearch('اسلام'));
      expect(normalizeForSearch('آمنة'), normalizeForSearch('امنه'));
    });

    test('unifies yaa/alef-maksura and taa-marbuta', () {
      expect(normalizeForSearch('على'), normalizeForSearch('علي'));
      expect(normalizeForSearch('مدرسة'), normalizeForSearch('مدرسه'));
    });

    test('removes tatweel / kashida', () {
      expect(normalizeForSearch('رواـــية'), normalizeForSearch('رواية'));
    });

    test('maps Arabic-Indic digits to ASCII', () {
      expect(normalizeForSearch('الفصل ١٢٣'), 'الفصل 123');
      expect(normalizeForSearch('۴۵۶'), '456'); // Persian digits
    });

    test('diacritic/variant-insensitive substring match (Arabic)', () {
      final needle = normalizeForSearch('رواية');
      expect(
        normalizeForSearch('الرِّوَايَةُ الكبيرة').contains(needle),
        isTrue,
      );
    });

    test('substring match still works for English', () {
      final needle = normalizeForSearch('novel');
      expect(normalizeForSearch('The Great NOVEL').contains(needle), isTrue);
    });
  });
}
