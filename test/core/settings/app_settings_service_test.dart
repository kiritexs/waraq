// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Phase 5c tests — AppSettingsService + resolveThemeMode.
//
// Drift-side service is fully testable against an in-memory DB;
// the resolveThemeMode function is pure Dart. Both live in the
// same file because the service is small.

import 'dart:async';

import 'package:drift/native.dart';
import 'package:material_ui/material_ui.dart' show Locale, ThemeMode;
import 'package:flutter_test/flutter_test.dart';

import 'package:novel/core/database/database.dart';
import 'package:novel/core/network/user_agent.dart';
import 'package:novel/core/settings/app_settings_service.dart';
import 'package:novel/core/theme/app_color_theme.dart';

AppSettingsService _make() {
  final db = AppDatabase.forTesting(NativeDatabase.memory());
  addTearDown(db.close);
  return AppSettingsService(db);
}

void main() {
  group('AppSettingsService — raw get/set/watch', () {
    test('get returns null for an unset key', () async {
      final svc = _make();
      expect(await svc.get('does_not_exist'), isNull);
    });

    test('set then get returns the persisted value', () async {
      final svc = _make();
      await svc.set('locale', 'ar');
      expect(await svc.get('locale'), 'ar');
    });

    test('set is idempotent — writing the same key twice overwrites', () async {
      final svc = _make();
      await svc.set('locale', 'en');
      await svc.set('locale', 'ar');
      expect(await svc.get('locale'), 'ar');
    });

    test(
      'watch emits null for missing keys, then the value on write',
      () async {
        final svc = _make();
        // Take two emissions: the initial (null) + post-write value.
        final stream = svc.watch('locale');
        final iter = StreamIterator(stream);
        try {
          expect(await iter.moveNext(), isTrue);
          expect(iter.current, isNull);
          await svc.set('locale', 'ar');
          expect(await iter.moveNext(), isTrue);
          expect(iter.current, 'ar');
        } finally {
          await iter.cancel();
        }
      },
    );

    test('watch stays quiet while OTHER keys are written', () async {
      // Drift re-runs the query on any write to the table. Re-emitting
      // the same value made a listener that writes a setting in response
      // to another loop forever (the errors screen marking its log seen).
      final svc = _make();
      await svc.set('locale', 'ar');
      final seen = <String?>[];
      final sub = svc.watch('locale').listen(seen.add);
      await pumpEventQueue();
      await svc.set('other', '1');
      await svc.set('other', '2');
      await pumpEventQueue();
      expect(seen, ['ar']);
      await svc.set('locale', 'en');
      await pumpEventQueue();
      expect(seen, ['ar', 'en']);
      await sub.cancel();
    });
  });

  group('AppSettingsService — failing sources', () {
    test('defaults to an empty map before any refresh has run', () async {
      final svc = _make();
      expect(await svc.getFailingSources(), isEmpty);
    });

    test('round-trips source ids and timestamps', () async {
      final svc = _make();
      final at = DateTime(2026, 5, 20, 9, 30);
      await svc.setFailingSources({'dead-source': at});
      expect(await svc.getFailingSources(), {'dead-source': at});
    });

    test('a corrupt stored value reads as "nothing is broken"', () async {
      // The alternative is a settings read that throws on every Browse
      // build — a garbled health map must degrade to no badges, never
      // to a broken screen.
      final svc = _make();
      await svc.set(AppSettingKeys.failingSources, 'not json at all');
      expect(await svc.getFailingSources(), isEmpty);

      await svc.set(AppSettingKeys.failingSources, '{"src": "not a date"}');
      expect(await svc.getFailingSources(), isEmpty);
    });

    test('watch re-emits when the map changes', () async {
      final svc = _make();
      final seen = <Map<String, DateTime>>[];
      final sub = svc.watchFailingSources().listen(seen.add);
      await pumpEventQueue();
      await svc.setFailingSources({'a': DateTime(2026, 1, 1)});
      await pumpEventQueue();
      await sub.cancel();
      expect(seen.first, isEmpty);
      expect(seen.last.keys, ['a']);
    });
  });

  group('AppSettingsService — typed NSFW accessors', () {
    test('getShowNsfwSources defaults to false when no row exists', () async {
      final svc = _make();
      expect(await svc.getShowNsfwSources(), isFalse);
    });

    test(
      'setShowNsfwSources(true) → getShowNsfwSources returns true',
      () async {
        final svc = _make();
        await svc.setShowNsfwSources(true);
        expect(await svc.getShowNsfwSources(), isTrue);
      },
    );

    test('toggling off persists false (not just absence)', () async {
      final svc = _make();
      await svc.setShowNsfwSources(true);
      await svc.setShowNsfwSources(false);
      expect(await svc.getShowNsfwSources(), isFalse);
      // And the row actually stores `'false'` — not deleted.
      expect(await svc.get(AppSettingKeys.showNsfwSources), 'false');
    });

    test('non-"true" values parse as false (safe default)', () async {
      final svc = _make();
      // Simulate a future binary writing a richer value or corruption.
      await svc.set(AppSettingKeys.showNsfwSources, 'maybe');
      expect(await svc.getShowNsfwSources(), isFalse);
    });
  });

  group('AppSettingsService — typed locale accessors', () {
    test('getLocale returns null when no row exists (follow system)', () async {
      final svc = _make();
      expect(await svc.getLocale(), isNull);
    });

    test('setLocale(Locale("ar")) → getLocale returns Locale("ar")', () async {
      final svc = _make();
      await svc.setLocale(const Locale('ar'));
      expect(await svc.getLocale(), const Locale('ar'));
    });

    test(
      'setLocale(null) clears the override and getLocale returns null',
      () async {
        final svc = _make();
        await svc.setLocale(const Locale('ar'));
        await svc.setLocale(null);
        expect(await svc.getLocale(), isNull);
      },
    );

    test('empty / whitespace stored value parses to null', () async {
      final svc = _make();
      await svc.set(AppSettingKeys.locale, '');
      expect(await svc.getLocale(), isNull);
    });
  });

  group('AppSettingsService — typed reader-theme-preset accessors', () {
    test('getReaderThemePreset defaults to followApp on a fresh DB', () async {
      final svc = _make();
      expect(await svc.getReaderThemePreset(), ReaderThemePreset.followApp);
    });

    test('set/get round-trips each preset', () async {
      final svc = _make();
      for (final p in ReaderThemePreset.values) {
        await svc.setReaderThemePreset(p);
        expect(await svc.getReaderThemePreset(), p);
      }
    });

    test('unknown stored value parses back to followApp', () async {
      final svc = _make();
      await svc.set(AppSettingKeys.readerThemePreset, 'high-contrast-v2');
      expect(await svc.getReaderThemePreset(), ReaderThemePreset.followApp);
    });
  });

  group('AppSettingsService — reader font size + line height', () {
    test('getReaderFontSize defaults to 18 on a fresh DB', () async {
      final svc = _make();
      expect(await svc.getReaderFontSize(), 18);
    });

    test('setReaderFontSize round-trips and clamps to [12, 28]', () async {
      final svc = _make();
      await svc.setReaderFontSize(20);
      expect(await svc.getReaderFontSize(), 20);

      // Below floor.
      await svc.setReaderFontSize(8);
      expect(await svc.getReaderFontSize(), 12);

      // Above ceiling.
      await svc.setReaderFontSize(40);
      expect(await svc.getReaderFontSize(), 28);
    });

    test('garbage stored value parses back to 18', () async {
      final svc = _make();
      await svc.set(AppSettingKeys.readerFontSize, 'large');
      expect(await svc.getReaderFontSize(), 18);
    });

    test('getReaderLineHeight defaults to 1.7 on a fresh DB', () async {
      final svc = _make();
      expect(await svc.getReaderLineHeight(), closeTo(1.7, 1e-9));
    });

    test('setReaderLineHeight round-trips and clamps to [1.4, 2.2]', () async {
      final svc = _make();
      await svc.setReaderLineHeight(1.9);
      expect(await svc.getReaderLineHeight(), closeTo(1.9, 1e-2));

      await svc.setReaderLineHeight(0.5);
      expect(await svc.getReaderLineHeight(), 1.4);

      await svc.setReaderLineHeight(3.0);
      expect(await svc.getReaderLineHeight(), 2.2);
    });
  });

  group(
    'AppSettingsService — reader text align / margin / paragraph spacing',
    () {
      test('getReaderTextAlign defaults to start', () async {
        final svc = _make();
        expect(await svc.getReaderTextAlign(), ReaderTextAlign.start);
      });

      test('setReaderTextAlign round-trips', () async {
        final svc = _make();
        await svc.setReaderTextAlign(ReaderTextAlign.justify);
        expect(await svc.getReaderTextAlign(), ReaderTextAlign.justify);
      });

      test('getReaderMargin defaults to normal', () async {
        final svc = _make();
        expect(await svc.getReaderMargin(), ReaderMargin.normal);
      });

      test('setReaderMargin round-trips all three values', () async {
        final svc = _make();
        for (final m in ReaderMargin.values) {
          await svc.setReaderMargin(m);
          expect(await svc.getReaderMargin(), m);
        }
      });

      test(
        'ReaderMargin.marginPx maps narrow/normal/wide to ascending values',
        () {
          expect(
            ReaderMargin.narrow.marginPx,
            lessThan(ReaderMargin.normal.marginPx),
          );
          expect(
            ReaderMargin.normal.marginPx,
            lessThan(ReaderMargin.wide.marginPx),
          );
        },
      );

      test(
        'paragraph spacing defaults to 0.7 + clamps to [0.4, 1.5]',
        () async {
          final svc = _make();
          expect(await svc.getReaderParagraphSpacing(), closeTo(0.7, 1e-9));
          await svc.setReaderParagraphSpacing(0.1);
          expect(await svc.getReaderParagraphSpacing(), 0.4);
          await svc.setReaderParagraphSpacing(3.0);
          expect(await svc.getReaderParagraphSpacing(), 1.5);
        },
      );
    },
  );

  group('AppSettingsService — library view mode + sort', () {
    test('library view mode defaults to grid', () async {
      final svc = _make();
      expect(await svc.getLibraryViewMode(), LibraryViewMode.grid);
    });

    test('library view mode round-trips list', () async {
      final svc = _make();
      await svc.setLibraryViewMode(LibraryViewMode.list);
      expect(await svc.getLibraryViewMode(), LibraryViewMode.list);
    });

    test('library sort defaults to title', () async {
      final svc = _make();
      expect(await svc.getLibrarySort(), LibrarySort.title);
    });

    test('library sort round-trips all values', () async {
      final svc = _make();
      for (final s in LibrarySort.values) {
        await svc.setLibrarySort(s);
        expect(await svc.getLibrarySort(), s);
      }
    });

    test('unknown sort key parses to title fallback', () async {
      final svc = _make();
      await svc.set(AppSettingKeys.librarySort, 'unread-count');
      expect(await svc.getLibrarySort(), LibrarySort.title);
    });
  });

  group('resolveReaderColors', () {
    test('followApp → both null (caller falls back to active scheme)', () {
      final c = resolveReaderColors(ReaderThemePreset.followApp);
      expect(c.background, isNull);
      expect(c.text, isNull);
    });

    test('light → white bg, dark text', () {
      final c = resolveReaderColors(ReaderThemePreset.light);
      expect(c.background, isNotNull);
      expect(c.text, isNotNull);
    });

    test('amoled → pure black bg', () {
      final c = resolveReaderColors(ReaderThemePreset.amoled);
      expect(c.background?.toARGB32().toRadixString(16), endsWith('000000'));
      expect(c.text, isNotNull);
    });
  });

  group('AppSettingsService — typed theme-mode accessors', () {
    test('getThemeMode defaults to system when no row is present', () async {
      final svc = _make();
      expect(await svc.getThemeMode(), AppThemeMode.system);
    });

    test('setThemeMode persists and getThemeMode reads it back', () async {
      final svc = _make();
      await svc.setThemeMode(AppThemeMode.dark);
      expect(await svc.getThemeMode(), AppThemeMode.dark);
    });

    test('unknown key value parses back to `system` (safe fallback)', () async {
      final svc = _make();
      // Simulate a future binary writing a value this build doesn't
      // know about (e.g., post-downgrade). We must not throw.
      await svc.set(AppSettingKeys.themeMode, 'midnight');
      expect(await svc.getThemeMode(), AppThemeMode.system);
    });
  });

  group('AppThemeMode.fromKey', () {
    test('maps each known string to the right enum', () {
      expect(AppThemeMode.fromKey('light'), AppThemeMode.light);
      expect(AppThemeMode.fromKey('dark'), AppThemeMode.dark);
      // Pure black was a mode before the dark styles; it reads as dark.
      expect(AppThemeMode.fromKey('amoled'), AppThemeMode.dark);
      expect(AppThemeMode.fromKey('system'), AppThemeMode.system);
    });

    test('null + garbage fall back to system', () {
      expect(AppThemeMode.fromKey(null), AppThemeMode.system);
      expect(AppThemeMode.fromKey(''), AppThemeMode.system);
      expect(AppThemeMode.fromKey('midnight'), AppThemeMode.system);
    });
  });

  group('resolveThemeMode', () {
    test('maps each mode to its ThemeMode', () {
      expect(resolveThemeMode(AppThemeMode.light), ThemeMode.light);
      expect(resolveThemeMode(AppThemeMode.dark), ThemeMode.dark);
      expect(resolveThemeMode(AppThemeMode.system), ThemeMode.system);
    });
  });

  group('AppSettingsService — colour theme and pure black', () {
    Future<AppThemeChoice> read(AppSettingsService svc) =>
        svc.watchThemeChoice().first;

    test('defaults to indigo, pure black off', () async {
      final svc = _make();
      expect(await read(svc), AppThemeChoice.fallback);
      expect(await svc.getThemeChoice(), AppThemeChoice.fallback);
    });

    test('persists the theme and the switch', () async {
      final svc = _make();
      await svc.setColorTheme(AppColorTheme.teal);
      await svc.setPureBlack(true);
      expect(
        await read(svc),
        const AppThemeChoice(theme: AppColorTheme.teal, pureBlack: true),
      );
    });

    test('an old pure-black mode reads as Dark + pure black', () async {
      final svc = _make();
      await svc.set(AppSettingKeys.themeMode, 'amoled');
      expect(await svc.getThemeMode(), AppThemeMode.dark);
      expect((await read(svc)).pureBlack, isTrue);
    });

    test('choosing a mode over an old pure-black one keeps black', () async {
      final svc = _make();
      await svc.set(AppSettingKeys.themeMode, 'amoled');
      await svc.setThemeMode(AppThemeMode.system);
      expect(await svc.getThemeMode(), AppThemeMode.system);
      expect((await read(svc)).pureBlack, isTrue);
    });

    test('the short-lived dark styles carry over', () async {
      for (final (style, theme, black) in [
        ('warm', AppColorTheme.indigo, false),
        ('graphite', AppColorTheme.mono, false),
        ('midnight', AppColorTheme.midnight, false),
        ('black', AppColorTheme.indigo, true),
      ]) {
        final svc = _make();
        await svc.set(AppSettingKeys.legacyDarkStyle, style);
        expect(
          await read(svc),
          AppThemeChoice(theme: theme, pureBlack: black),
          reason: style,
        );
      }
    });

    test('a chosen theme and switch win over the old rows', () async {
      final svc = _make();
      await svc.set(AppSettingKeys.legacyDarkStyle, 'black');
      await svc.setColorTheme(AppColorTheme.rose);
      await svc.setPureBlack(false);
      expect(
        await read(svc),
        const AppThemeChoice(theme: AppColorTheme.rose, pureBlack: false),
      );
    });

    test('an unknown stored theme falls back to indigo', () async {
      final svc = _make();
      await svc.set(AppSettingKeys.colorTheme, 'sepia-future');
      expect((await read(svc)).theme, AppColorTheme.indigo);
    });

    test('emits again when the theme changes', () async {
      final svc = _make();
      final seen = <AppColorTheme>[];
      final sub = svc.watchThemeChoice().listen((c) => seen.add(c.theme));
      await pumpEventQueue();
      await svc.setColorTheme(AppColorTheme.amber);
      await pumpEventQueue();
      await sub.cancel();
      expect(seen, [AppColorTheme.indigo, AppColorTheme.amber]);
    });
  });

  group('AppSettingsService — refresh timestamps', () {
    test('both accessors return null on a fresh DB', () async {
      final svc = _make();
      expect(await svc.getLastRefreshedAt(), isNull);
      expect(await svc.getPreviousRefreshedAt(), isNull);
    });

    test(
      'first stampRefreshNow writes last only, previous stays null',
      () async {
        final svc = _make();
        final t1 = DateTime(2026, 5, 26, 12, 0, 0);
        await svc.stampRefreshNow(t1);
        expect(await svc.getLastRefreshedAt(), t1);
        expect(await svc.getPreviousRefreshedAt(), isNull);
      },
    );

    test(
      'second stampRefreshNow shifts the prior last into previous',
      () async {
        final svc = _make();
        final t1 = DateTime(2026, 5, 25, 9, 30, 0);
        final t2 = DateTime(2026, 5, 26, 9, 30, 0);
        await svc.stampRefreshNow(t1);
        await svc.stampRefreshNow(t2);
        expect(await svc.getLastRefreshedAt(), t2);
        expect(await svc.getPreviousRefreshedAt(), t1);
      },
    );

    test('a third stamp moves only the most recent into previous', () async {
      final svc = _make();
      final t1 = DateTime(2026, 5, 24, 0);
      final t2 = DateTime(2026, 5, 25, 0);
      final t3 = DateTime(2026, 5, 26, 0);
      await svc.stampRefreshNow(t1);
      await svc.stampRefreshNow(t2);
      await svc.stampRefreshNow(t3);
      expect(await svc.getLastRefreshedAt(), t3);
      // Previous is t2, not t1 — only one step of history is kept.
      expect(await svc.getPreviousRefreshedAt(), t2);
    });

    test('watchLastRefreshedAt emits null then the stamped value', () async {
      final svc = _make();
      final iter = StreamIterator(svc.watchLastRefreshedAt());
      try {
        expect(await iter.moveNext(), isTrue);
        expect(iter.current, isNull);
        final t = DateTime(2026, 5, 26, 12);
        await svc.stampRefreshNow(t);
        expect(await iter.moveNext(), isTrue);
        expect(iter.current, t);
      } finally {
        await iter.cancel();
      }
    });

    test('corrupted ISO string parses back to null', () async {
      final svc = _make();
      await svc.set(AppSettingKeys.updatesLastRefreshedAt, 'not a date');
      expect(await svc.getLastRefreshedAt(), isNull);
    });
  });

  group('AppSettingsService — User-Agent accessors', () {
    test('getUserAgent defaults to the built-in UA on a fresh DB', () async {
      final svc = _make();
      expect(await svc.getUserAgent(), defaultUserAgent);
      expect(await svc.getUserAgentOverride(), isNull);
    });

    test('setUserAgent persists a custom value', () async {
      final svc = _make();
      await svc.setUserAgent('CustomUA/1.0');
      expect(await svc.getUserAgent(), 'CustomUA/1.0');
      expect(await svc.getUserAgentOverride(), 'CustomUA/1.0');
    });

    test('whitespace around a custom value is trimmed', () async {
      final svc = _make();
      await svc.setUserAgent('  Trimmed/2.0  ');
      expect(await svc.getUserAgent(), 'Trimmed/2.0');
    });

    test('setUserAgent(null) clears the override (back to default)', () async {
      final svc = _make();
      await svc.setUserAgent('CustomUA/1.0');
      await svc.setUserAgent(null);
      expect(await svc.getUserAgentOverride(), isNull);
      expect(await svc.getUserAgent(), defaultUserAgent);
    });

    test(
      'setting the value equal to the default clears the override',
      () async {
        final svc = _make();
        await svc.setUserAgent(defaultUserAgent);
        // Stored as empty (= "use default"), not a redundant custom row.
        expect(await svc.get(AppSettingKeys.userAgent), '');
        expect(await svc.getUserAgentOverride(), isNull);
        expect(await svc.getUserAgent(), defaultUserAgent);
      },
    );

    test('blank/whitespace stored value resolves to the default', () async {
      final svc = _make();
      await svc.set(AppSettingKeys.userAgent, '   ');
      expect(await svc.getUserAgent(), defaultUserAgent);
      expect(await svc.getUserAgentOverride(), isNull);
    });

    test('watchUserAgent emits default then the custom value', () async {
      final svc = _make();
      final iter = StreamIterator(svc.watchUserAgent());
      try {
        expect(await iter.moveNext(), isTrue);
        expect(iter.current, defaultUserAgent);
        await svc.setUserAgent('Watched/3.0');
        expect(await iter.moveNext(), isTrue);
        expect(iter.current, 'Watched/3.0');
      } finally {
        await iter.cancel();
      }
    });

    test('setUserAgent strips surrounding quotes pasted from code', () async {
      final svc = _make();
      await svc.setUserAgent("'CodeCopied/1.0'");
      expect(await svc.getUserAgent(), 'CodeCopied/1.0');
      expect(await svc.getUserAgentOverride(), 'CodeCopied/1.0');
    });
  });

  group('UserAgentStore', () {
    test('current defaults to the built-in UA', () {
      UserAgentStore.instance.set(null); // reset the process-wide singleton
      expect(UserAgentStore.instance.current, defaultUserAgent);
    });

    test('set stores a custom value; blank/null resets to default', () {
      UserAgentStore.instance.set('StoreUA/1.0');
      expect(UserAgentStore.instance.current, 'StoreUA/1.0');
      UserAgentStore.instance.set('   ');
      expect(UserAgentStore.instance.current, defaultUserAgent);
      UserAgentStore.instance.set('StoreUA/2.0');
      UserAgentStore.instance.set(null);
      expect(UserAgentStore.instance.current, defaultUserAgent);
    });

    test('set strips surrounding quotes (pasted from code)', () {
      UserAgentStore.instance.set("'Quoted/1.0'");
      expect(UserAgentStore.instance.current, 'Quoted/1.0');
      UserAgentStore.instance.set('"  Quoted/2.0  "');
      expect(UserAgentStore.instance.current, 'Quoted/2.0');
      UserAgentStore.instance.set(null); // reset the singleton
    });
  });

  group('stripSurroundingQuotes', () {
    test('removes single + double surrounding quotes and trims', () {
      expect(stripSurroundingQuotes("'abc'"), 'abc');
      expect(stripSurroundingQuotes('"abc"'), 'abc');
      expect(stripSurroundingQuotes("  'abc'  "), 'abc');
      expect(stripSurroundingQuotes('"\'abc\'"'), 'abc'); // nested
    });

    test('leaves an unquoted value untouched (apart from trim)', () {
      expect(stripSurroundingQuotes('Mozilla/5.0'), 'Mozilla/5.0');
      expect(stripSurroundingQuotes('  Mozilla/5.0  '), 'Mozilla/5.0');
    });

    test('keeps a non-matching pair / internal apostrophe', () {
      expect(stripSurroundingQuotes("it's fine"), "it's fine");
      expect(stripSurroundingQuotes('\'mismatch"'), '\'mismatch"');
    });
  });
}
