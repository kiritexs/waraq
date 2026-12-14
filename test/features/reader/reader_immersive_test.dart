// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Hiding the reader's chrome must take the SYSTEM bars with it.
//
// Mihon's reader does this in `setMenuVisibility`: showing the menu
// calls `show(systemBars)`, hiding it calls `hide(systemBars)` when the
// `fullscreen` preference is on — and that preference defaults on. One
// tap, whole screen.
//
// Ours did half of it. `_chromeVisible` hid the app's own top bar and
// dock, but `main()` had set `SystemUiMode.edgeToEdge` once, globally,
// so Android's status and navigation bars stayed put. "Distraction-free"
// still spent two strips of a phone screen on a clock and three buttons.
//
// The first attempt used `SystemChrome.setEnabledSystemUIMode(
// immersiveSticky)` and shipped a BLACK BAR where the status bar had
// been: Flutter takes its legacy path for that mode, turning
// `setDecorFitsSystemWindows` back ON so the window stops drawing under
// the bars, then applying `View.SYSTEM_UI_FLAG_*` flags its own source
// says Android ignores at API 36 — which this app targets. Bars stayed,
// window shrank, the gap rendered as window background.
//
// So the reader drives `WindowInsetsControllerCompat` through a channel
// instead, exactly as Mihon does. These tests watch that channel.
//
// The restore is the part worth guarding hardest: the window state is
// process-wide, so a reader that leaves without putting the bars back
// takes them from the ENTIRE APP, with no way for the user to get them
// back short of restarting it.

import 'package:drift/native.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:novel/core/database/database.dart';
import 'package:novel/core/database/database_provider.dart';
import 'package:novel/core/plugins/plugin_providers.dart';
import 'package:novel/core/plugins/plugin_service.dart';
import 'package:novel/core/settings/app_settings_service.dart';
import 'package:novel/features/reader/ui/reader_screen.dart';
import 'package:novel/l10n/app_localizations_delegates.dart';
import 'package:novel/l10n/generated/app_localizations.dart';

/// Serves one chapter body; everything else throws if the reader
/// unexpectedly reaches for it.
class _FakePlugins implements PluginService {
  _FakePlugins(this.body);

  final Map<String, dynamic> body;

  @override
  Future<Map<String, dynamic>> getChapter(String p, String url) async => body;

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

/// Records every `setImmersive` the reader asks the platform for.
class _SystemUiRecorder {
  static const _channel = MethodChannel('app.waraq.reader/immersive');

  /// true = hide the bars, false = restore them.
  final List<bool> modes = [];

  void install(WidgetTester tester) {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(_channel, (
      call,
    ) async {
      if (call.method == 'setImmersive') {
        modes.add((call.arguments as Map)['enabled'] as bool);
      }
      return null;
    });
  }

  bool? get last => modes.isEmpty ? null : modes.last;
}

Future<({AppDatabase db, int chapterId})> _seed() async {
  final db = AppDatabase.forTesting(NativeDatabase.memory());
  final novelId = await db
      .into(db.novels)
      .insert(
        NovelsCompanion.insert(
          sourceId: 'p',
          url: 'https://x.test/n',
          title: 'Test Novel',
        ),
      );
  final chapterId = await db
      .into(db.chapters)
      .insert(
        ChaptersCompanion.insert(
          novelId: novelId,
          url: 'https://x.test/n/c1',
          name: 'Chapter 1',
        ),
      );
  return (db: db, chapterId: chapterId);
}

Widget _wrap({
  required AppDatabase db,
  required PluginService service,
  required int chapterId,
}) {
  return ProviderScope(
    overrides: [
      databaseProvider.overrideWithValue(db),
      pluginServiceProvider.overrideWith((ref) async => service),
    ],
    child: MaterialApp(
      localizationsDelegates: kAppLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: ReaderScreen(chapterId: chapterId),
    ),
  );
}

/// Drift stream cleanup drain.
Future<void> _settle(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pumpAndSettle();
}

void main() {
  late _SystemUiRecorder ui;

  setUp(() => ui = _SystemUiRecorder());
  tearDown(() {
    // Leave the channel as we found it for whatever runs next.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('app.waraq.reader/immersive'),
          null,
        );
  });

  /// Long enough to actually scroll — the auto-hide logic only engages
  /// past 24px, so a two-line chapter can never exercise it.
  PluginService plugins() => _FakePlugins({
    'paragraphs': <String>[
      'The hammer fell.',
      for (var i = 0; i < 40; i++) 'Sparks scattered across the floor. $i',
    ],
  });

  testWidgets('tapping the page hides the system bars too', (tester) async {
    final seeded = await _seed();
    addTearDown(seeded.db.close);
    ui.install(tester);

    await tester.pumpWidget(
      _wrap(db: seeded.db, service: plugins(), chapterId: seeded.chapterId),
    );
    await tester.pumpAndSettle();

    // Chrome starts visible → bars shown.
    expect(ui.last, isFalse);

    await tester.tap(find.text('The hammer fell.'));
    await tester.pumpAndSettle();

    expect(
      ui.last,
      isTrue,
      reason:
          'the app chrome hid but the status and navigation bars stayed — '
          'that is the half-immersive reader this exists to prevent',
    );

    // And tapping back brings them with it.
    await tester.tap(find.text('The hammer fell.'));
    await tester.pumpAndSettle();
    expect(ui.last, isFalse);
  });

  testWidgets('scrolling back up brings the system bars with it', (
    tester,
  ) async {
    // The commonest gesture in the reader, and the one transition that
    // did not move the bars: read forward (chrome and bars hide), then
    // scroll back up. The top bar and dock slid in over a screen that
    // still had no status or navigation bar — half-immersive, which is
    // the state this whole feature exists to remove.
    final seeded = await _seed();
    addTearDown(seeded.db.close);
    ui.install(tester);

    await tester.pumpWidget(
      _wrap(db: seeded.db, service: plugins(), chapterId: seeded.chapterId),
    );
    await tester.pumpAndSettle();

    final list = find.byType(Scrollable).first;
    // Down past the 24px "near the top" band and the 12px direction
    // threshold, so the chrome auto-hides.
    await tester.drag(list, const Offset(0, -260));
    await tester.pumpAndSettle();
    expect(
      ui.last,
      isTrue,
      reason: 'scrolling down should have hidden the bars',
    );

    // Back up.
    await tester.drag(list, const Offset(0, 120));
    await tester.pumpAndSettle();

    expect(
      ui.last,
      isFalse,
      reason:
          'the chrome came back but the system bars stayed hidden — the '
          'half-immersive state again',
    );

    await _settle(tester);
  });

  testWidgets('leaving the reader always puts the bars back', (tester) async {
    // The severe one. The mode is process-wide, so a reader that exits
    // while immersive would strip the system bars from every other
    // screen in the app.
    final seeded = await _seed();
    addTearDown(seeded.db.close);
    ui.install(tester);

    await tester.pumpWidget(
      _wrap(db: seeded.db, service: plugins(), chapterId: seeded.chapterId),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('The hammer fell.'));
    await tester.pumpAndSettle();
    expect(ui.last, isTrue);

    // Tear the reader down mid-immersion.
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();

    expect(
      ui.last,
      isFalse,
      reason:
          'the reader left the whole app without system bars, and nothing '
          'short of a restart would bring them back',
    );
  });

  testWidgets('with the setting off the bars stay put', (tester) async {
    // The escape hatch: someone who wants the clock visible while
    // reading turns Full screen off, and hiding the chrome then only
    // hides the app's own bars.
    final seeded = await _seed();
    addTearDown(seeded.db.close);
    await AppSettingsService(seeded.db).setReaderImmersive(false);
    ui.install(tester);

    await tester.pumpWidget(
      _wrap(db: seeded.db, service: plugins(), chapterId: seeded.chapterId),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('The hammer fell.'));
    await tester.pumpAndSettle();

    expect(
      ui.modes,
      isNot(contains(true)),
      reason: 'the setting was off and the system bars were hidden anyway',
    );
  });
}
