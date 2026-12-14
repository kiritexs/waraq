// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Accessibility regression harness.
//
// These guidelines are what surfaced the real defects fixed alongside this
// file: a 42x42 primary nav target (under BOTH the iOS 44pt and Android
// 48dp minimums), `scheme.outline` (a hairline-BORDER token, 1.22:1) used
// as a text colour, and a nav label that overflowed its fixed-height pill
// at large text scale — sooner in Arabic than in English.
//
// Runs the real app shell against an in-memory DB, so it exercises the
// shipped widget tree rather than a synthetic one.
//
// Everything runs on the iOS platform for two reasons: it is the platform
// whose native feel we target, and the iOS type scale uses the OS system
// font rather than google_fonts — so these tests never touch the network,
// which the test binding stubs with a 400. The override is set and cleared
// INSIDE each test body: flutter_test asserts all foundation debug vars are
// unset when the body returns, which happens before `tearDown` runs.

import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:novel/app.dart';
import 'package:novel/core/database/database.dart';
import 'package:novel/core/database/database_provider.dart';
import 'support/onboarded.dart';

Future<void> _pumpApp(WidgetTester tester) async {
  final db = AppDatabase.forTesting(NativeDatabase.memory());
  addTearDown(db.close);
  await seedOnboarded(db);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [databaseProvider.overrideWithValue(db)],
      child: const NovelApp(),
    ),
  );
  await tester.pumpAndSettle();
}

/// Runs [body] with the iOS platform active, always restoring the global.
Future<void> _onIOS(Future<void> Function() body) async {
  debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
  try {
    await body();
  } finally {
    debugDefaultTargetPlatformOverride = null;
  }
}

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets('shell meets tap-target, contrast and labelling guidelines', (
    tester,
  ) async {
    await _onIOS(() async {
      final handle = tester.ensureSemantics();
      await _pumpApp(tester);

      // 48dp Android / 44pt iOS minimums — the floating nav tiles were 42.
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
      // Every tappable thing needs an accessible name.
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      // Text must clear WCAG AA against what's painted behind it.
      await expectLater(tester, meetsGuideline(textContrastGuideline));

      handle.dispose();
    });
  });

  // Fixed-height chrome (the nav pill) is where text scaling actually
  // breaks. Sweep the scales a user can really set, in both locales —
  // Arabic labels are longer, so it overflows there first.
  for (final locale in const [Locale('en'), Locale('ar')]) {
    for (final scale in const [1.0, 1.3, 2.0]) {
      testWidgets('no overflow at textScale $scale (${locale.languageCode})', (
        tester,
      ) async {
        await _onIOS(() async {
          final errors = <FlutterErrorDetails>[];
          final prior = FlutterError.onError;
          FlutterError.onError = errors.add;

          tester.platformDispatcher.textScaleFactorTestValue = scale;
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

          await _pumpApp(tester);

          FlutterError.onError = prior;
          final overflows = errors
              .where((e) => e.exceptionAsString().contains('overflowed'))
              .toList();
          expect(
            overflows,
            isEmpty,
            reason:
                'Layout overflowed at textScale $scale in '
                '${locale.languageCode}:\n'
                '${overflows.map((e) => e.exceptionAsString()).join('\n')}',
          );
        });
      });
    }
  }
}
