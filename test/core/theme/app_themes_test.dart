// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Every colour theme, in light, dark and pure black, must read well and
// must step up from the page. The first dark theme drew page, panels and
// nav in one near-black, and the app looked like a single black sheet.

import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:novel/core/theme/app_color_theme.dart';
import 'package:novel/core/theme/app_palette.dart';

double _contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

void main() {
  for (final theme in AppColorTheme.values) {
    for (final (name, scheme) in [
      ('light', AppPalette.light(theme)),
      ('dark', AppPalette.dark(theme)),
      ('pure black', AppPalette.dark(theme, true)),
    ]) {
      group('${theme.name} $name', () {
        final surfaces = {
          'surface': scheme.surface,
          'containerLow': scheme.surfaceContainerLow,
          'container': scheme.surfaceContainer,
          'containerHigh': scheme.surfaceContainerHigh,
          'containerHighest': scheme.surfaceContainerHighest,
        };

        test('text and accent pass WCAG AA on every surface', () {
          for (final MapEntry(key: where, value: bg) in surfaces.entries) {
            for (final MapEntry(key: role, value: fg) in {
              'onSurface': scheme.onSurface,
              'onSurfaceVariant': scheme.onSurfaceVariant,
              'primary': scheme.primary,
            }.entries) {
              expect(
                _contrast(fg, bg),
                greaterThanOrEqualTo(4.5),
                reason: '$role on $where',
              );
            }
          }
        });

        test('text on the accent and on its container passes AA', () {
          expect(
            _contrast(scheme.onPrimary, scheme.primary),
            greaterThanOrEqualTo(4.5),
          );
          expect(
            _contrast(scheme.onPrimaryContainer, scheme.primaryContainer),
            greaterThanOrEqualTo(4.5),
          );
        });

        test('a panel can be told from the page without its hairline', () {
          expect(
            _contrast(scheme.surfaceContainerLow, scheme.surface),
            greaterThanOrEqualTo(1.04),
          );
        });

        if (scheme.brightness == Brightness.dark) {
          test('panels, raised surfaces and overlays step up', () {
            final steps = [
              scheme.surface,
              scheme.surfaceContainerLow,
              scheme.surfaceContainerHigh,
              scheme.surfaceContainerHighest,
            ].map((c) => c.computeLuminance()).toList();
            for (var i = 1; i < steps.length; i++) {
              expect(steps[i], greaterThan(steps[i - 1]), reason: 'step $i');
            }
          });

          test('body text is not pure white (it glows on a dark page)', () {
            expect(scheme.onSurface, isNot(const Color(0xFFFFFFFF)));
          });
        }
      });
    }
  }

  test('pure black keeps a black page and the theme accent', () {
    final s = AppPalette.dark(AppColorTheme.teal, true);
    expect(s.surface, const Color(0xFF000000));
    expect(s.primary, AppPalette.dark(AppColorTheme.teal).primary);
  });

  test('indigo is the original design', () {
    expect(AppPalette.light().primary, const Color(0xFF4F46E5));
    expect(AppPalette.light().surface, const Color(0xFFFBF8F1));
    expect(AppPalette.dark().surface, const Color(0xFF161513));
  });

  test('no theme accent can be mistaken for the error colour', () {
    for (final theme in AppColorTheme.values) {
      for (final s in [AppPalette.light(theme), AppPalette.dark(theme)]) {
        final a = HSLColor.fromColor(s.primary).hue;
        final e = HSLColor.fromColor(s.error).hue;
        final apart = (a - e).abs() % 360;
        expect(
          math.min(apart, 360 - apart) > 15 ||
              HSLColor.fromColor(s.primary).saturation < 0.2,
          isTrue,
          reason: '${theme.name} accent vs error hue',
        );
      }
    }
  });
}
