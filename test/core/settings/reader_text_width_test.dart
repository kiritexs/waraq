// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// How wide the reading column may grow on a wide window.
//
// It used to be a fixed 720 px, centred, with no setting: on a maximised
// desktop window the chapter sat in a strip in the middle of the screen.
// Now it is a choice, counted in characters so the line length holds
// when the font grows.

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:novel/core/database/database.dart';
import 'package:novel/core/settings/app_settings_service.dart';

void main() {
  test('Normal at 18 sp lands where the old fixed cap was', () {
    // 70 characters × 18 × 0.5 + 2 × 28 (the normal margin).
    expect(ReaderTextWidth.normal.maxColumnWidth(fontSize: 18), 686);
  });

  test('the column grows with the font, so the line length holds', () {
    final at18 = ReaderTextWidth.normal.maxColumnWidth(fontSize: 18);
    final at24 = ReaderTextWidth.normal.maxColumnWidth(fontSize: 24);
    expect(at24, greaterThan(at18));
    expect(at24, 70 * 24 * kReaderGlyphEm + 56);
  });

  test('the presets get wider in order, and Full is the whole window', () {
    double w(ReaderTextWidth t) => t.maxColumnWidth(fontSize: 18);
    expect(w(ReaderTextWidth.narrow), lessThan(w(ReaderTextWidth.normal)));
    expect(w(ReaderTextWidth.normal), lessThan(w(ReaderTextWidth.wide)));
    expect(w(ReaderTextWidth.full), double.infinity);
  });

  test('the column does not move with the chosen margin', () {
    // The margin is padding INSIDE the column. Had the column grown with
    // it, a bigger margin would only have made the column bigger and the
    // text would never have moved — which is what happened.
    expect(
      ReaderTextWidth.normal.maxColumnWidth(fontSize: 18),
      70 * 18 * kReaderGlyphEm + 2 * ReaderMargin.normal.marginPx,
    );
  });

  test('an unknown or missing value reads as Normal', () {
    expect(ReaderTextWidth.fromKey(null), ReaderTextWidth.normal);
    expect(ReaderTextWidth.fromKey('huge'), ReaderTextWidth.normal);
  });

  test('the choice persists', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final svc = AppSettingsService(db);
    expect(await svc.getReaderTextWidth(), ReaderTextWidth.normal);

    await svc.setReaderTextWidth(ReaderTextWidth.full);

    expect(await svc.getReaderTextWidth(), ReaderTextWidth.full);
  });
}
