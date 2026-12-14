// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:novel/core/settings/app_settings_service.dart';
import 'package:novel/features/reader/ui/reader_measure.dart';

void main() {
  const style = TextStyle(fontSize: 20);

  test('too little text: the half-em estimate', () {
    expect(
      measureGlyphEm(
        paragraphs: const ['Short.'],
        style: style,
        direction: TextDirection.ltr,
      ),
      kReaderGlyphEm,
    );
  });

  testWidgets('measures the drawn width, within a sane range', (tester) async {
    // The test font draws every glyph a full em wide: measured 1.0,
    // clamped to the ceiling — proof the width is measured, not assumed.
    final em = measureGlyphEm(
      paragraphs: [List.filled(30, 'measured words').join(' ')],
      style: style,
      direction: TextDirection.ltr,
    );
    expect(em, 0.7);
  });

  test('a pinned value wins (for tests about other things)', () {
    debugGlyphEmOverride = 0.42;
    addTearDown(() => debugGlyphEmOverride = null);
    expect(
      measureGlyphEm(
        paragraphs: [List.filled(30, 'measured words').join(' ')],
        style: style,
        direction: TextDirection.ltr,
      ),
      0.42,
    );
  });
}
