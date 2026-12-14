// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Whether the floating dock can be seen against the page it sits on.
//
// The dock was given the reading palette's TEXT colour and nothing
// else, so its fill and border fell back to the app `ColorScheme` while
// the page came from the reader preset. Sepia under a dark app theme
// put a charcoal pill on cream paper. The reverse — a light app theme
// with the AMOLED reader preset — painted near-white icons on a
// near-white pill, which is not a mismatch but an invisible control.
//
// So the assertion is contrast, not appearance: whatever the dock is
// filled with, the icons drawn on it have to be legible.

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:novel/core/settings/app_settings_service.dart';

/// WCAG relative-luminance contrast ratio, 1..21.
double contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final hi = la > lb ? la : lb;
  final lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  const themed = [
    ReaderThemePreset.light,
    ReaderThemePreset.sepia,
    ReaderThemePreset.dark,
    ReaderThemePreset.amoled,
  ];

  test('following the app theme leaves the ColorScheme in charge', () {
    final colors = resolveReaderColors(ReaderThemePreset.followApp);
    final dock = readerDockColors(
      background: colors.background,
      text: colors.text,
    );
    expect(dock.surface, isNull);
    expect(dock.border, isNull);
  });

  for (final preset in themed) {
    test('${preset.name}: the icons are legible on the dock', () {
      final colors = resolveReaderColors(preset);
      final dock = readerDockColors(
        background: colors.background,
        text: colors.text,
      );
      expect(dock.surface, isNotNull);
      expect(
        contrast(colors.text!, dock.surface!),
        greaterThanOrEqualTo(4.5),
        reason: 'the dock icons are not readable in ${preset.name}',
      );
    });

    test('${preset.name}: the dock belongs to the page, not the app', () {
      // Close to the page colour — a few percent of lift, no more. This
      // is what fails when the fill comes from the app ColorScheme: a
      // dark-mode surface against a cream page is nowhere near it.
      final colors = resolveReaderColors(preset);
      final dock = readerDockColors(
        background: colors.background,
        text: colors.text,
      );
      expect(
        contrast(colors.background!, dock.surface!),
        lessThan(1.5),
        reason: 'the dock is a different colour from the page it sits on',
      );
      expect(
        dock.surface,
        isNot(colors.background),
        reason: 'with no lift at all the dock has no edge',
      );
    });
  }
}
