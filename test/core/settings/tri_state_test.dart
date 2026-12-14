// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Tri-state filters.
//
// The whole reason this exists is the EXCLUDE half: a boolean filter can
// show you what is downloaded but never what isn't, and "what isn't
// downloaded" is the query you actually run before going offline. So the
// tests below care most about `excluded` behaving as a real filter
// rather than a synonym for off.

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:novel/core/database/database.dart';
import 'package:novel/core/settings/app_settings_service.dart';

void main() {
  group('matches', () {
    test('ignored lets everything through', () {
      expect(TriState.ignored.matches(true), isTrue);
      expect(TriState.ignored.matches(false), isTrue);
    });

    test('included keeps only novels with the property', () {
      expect(TriState.included.matches(true), isTrue);
      expect(TriState.included.matches(false), isFalse);
    });

    test('excluded keeps only novels WITHOUT it', () {
      // Not a synonym for off — this is the half a boolean filter
      // cannot express.
      expect(TriState.excluded.matches(false), isTrue);
      expect(TriState.excluded.matches(true), isFalse);
    });
  });

  group('cycling', () {
    test('one tap target reaches every state and returns to off', () {
      var s = TriState.ignored;
      s = s.next;
      expect(s, TriState.included);
      s = s.next;
      expect(s, TriState.excluded);
      s = s.next;
      expect(s, TriState.ignored);
    });
  });

  group('persistence', () {
    late AppDatabase db;
    late AppSettingsService settings;

    setUp(() {
      db = AppDatabase.forTesting(NativeDatabase.memory());
      settings = AppSettingsService(db);
    });
    tearDown(() => db.close());

    test('all three filters default to off', () async {
      // A fresh library must show everything. A filter silently on is
      // indistinguishable from an empty library.
      expect(await settings.getLibraryDownloadedFilter(), TriState.ignored);
      expect(await settings.getLibraryStartedFilter(), TriState.ignored);
      expect(await settings.getLibraryBookmarkedFilter(), TriState.ignored);
    });

    test('each round-trips independently', () async {
      await settings.setLibraryDownloadedFilter(TriState.excluded);
      await settings.setLibraryStartedFilter(TriState.included);

      expect(await settings.getLibraryDownloadedFilter(), TriState.excluded);
      expect(await settings.getLibraryStartedFilter(), TriState.included);
      expect(await settings.getLibraryBookmarkedFilter(), TriState.ignored);
    });

    test('an unrecognised stored value falls back to off', () async {
      // Erring toward "show everything" — the alternative is a library
      // that looks empty for a reason the user cannot see.
      await settings.set(AppSettingKeys.libraryStartedFilter, 'maybe');
      expect(await settings.getLibraryStartedFilter(), TriState.ignored);
    });

    test('fromKey round-trips every value', () {
      for (final v in TriState.values) {
        expect(TriState.fromKey(v.key), v);
      }
    });
  });
}
