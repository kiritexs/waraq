// Widget test for AboutScreen — Phase 5c.
//
// Asserts the identity block + detail rows render and that tapping
// the source-code row copies the URL to the platform clipboard.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:novel/features/more/ui/about_screen.dart';
import 'package:novel/l10n/generated/app_localizations.dart';

Widget _wrap() {
  return MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: const AboutScreen(),
  );
}

void main() {
  testWidgets('renders app identity + license + repo + copyright', (
    tester,
  ) async {
    await tester.pumpWidget(_wrap());
    await tester.pumpAndSettle();

    expect(find.text('Novel'), findsOneWidget); // app name
    expect(find.text('v0.1.0'), findsOneWidget); // version chip
    expect(find.text('License'), findsOneWidget);
    expect(find.text('Waraq Source-Available License'), findsOneWidget);
    expect(find.text('Source code'), findsOneWidget);
    expect(find.text('https://github.com/kiritexs/novel'), findsOneWidget);
    expect(find.text('Copyright'), findsOneWidget);
  });

  testWidgets('tapping the source-code row copies the URL to the clipboard', (
    tester,
  ) async {
    // Intercept Clipboard.setData calls so the test doesn't need a
    // real platform implementation.
    final captured = <String>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            final args = call.arguments as Map?;
            final text = args?['text'] as String?;
            if (text != null) captured.add(text);
          }
          return null;
        });

    await tester.pumpWidget(_wrap());
    await tester.pumpAndSettle();

    await tester.tap(find.text('https://github.com/kiritexs/novel'));
    await tester.pumpAndSettle();

    expect(captured, ['https://github.com/kiritexs/novel']);
    expect(find.text('Link copied to clipboard'), findsOneWidget);

    // Restore default handler — keeps subsequent tests in the file
    // hermetic if any get added.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
  });
}
