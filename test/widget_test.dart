// Smoke test — verify the app boots, the router resolves to the Library
// landing screen, and no exceptions surface during build.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:novel/app.dart';

void main() {
  testWidgets('NovelApp boots and lands on Library', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const ProviderScope(child: NovelApp()));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    // Library is the initial route per createAppRouter().
    expect(find.text('Library'), findsAtLeast(1));
  });
}
