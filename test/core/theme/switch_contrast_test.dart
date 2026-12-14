// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:novel/core/theme/app_theme.dart';
import 'package:novel/core/theme/app_color_theme.dart';

double _luminance(Color c) {
  double ch(double v) =>
      v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * ch(c.r) + 0.7152 * ch(c.g) + 0.0722 * ch(c.b);
}

double _contrast(Color a, Color b) {
  final la = _luminance(a), lb = _luminance(b);
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

void main() {
  for (final (name, theme) in [
    for (final theme in AppColorTheme.values) ...[
      ('${theme.name} light', buildLightTheme(theme: theme)),
      ('${theme.name} dark', buildDarkTheme(theme: theme)),
      ('${theme.name} black', buildDarkTheme(theme: theme, pureBlack: true)),
    ],
  ]) {
    test('$name: an "off" switch is visible (WCAG 3:1 for a control)', () {
      // The report: "off" measured 1.1:1 on a settings panel and looked
      // disabled. Panels are `surfaceContainerLow`.
      final s = theme.switchTheme;
      final panel = theme.colorScheme.surfaceContainerLow;
      final off = <WidgetState>{};
      expect(
        _contrast(s.thumbColor!.resolve(off)!, panel),
        greaterThanOrEqualTo(3),
      );
      expect(
        _contrast(s.trackOutlineColor!.resolve(off)!, panel),
        greaterThanOrEqualTo(3),
      );
    });

    test('$name: a disabled switch does not look like an enabled "off"', () {
      final s = theme.switchTheme;
      expect(
        s.thumbColor!.resolve({WidgetState.disabled}),
        isNot(s.thumbColor!.resolve(<WidgetState>{})),
      );
      expect(
        s.trackOutlineColor!.resolve({WidgetState.disabled}),
        isNot(s.trackOutlineColor!.resolve(<WidgetState>{})),
      );
    });
  }
}
