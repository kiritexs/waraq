// Smoke test — verify the app boots, the ProviderScope wraps it, and
// the bootstrap placeholder renders. Replaces the auto-generated counter
// test from `flutter create`.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:novel/app.dart';

void main() {
  testWidgets('NovelApp boots and renders the bootstrap placeholder',
      (WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(child: NovelApp()));

    expect(find.text('Novel'), findsOneWidget);
    expect(find.text('Phase 1.1 — Bootstrap'), findsOneWidget);
  });
}
