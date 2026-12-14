// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Chapter-number recognition.
//
// Cases are taken from Mihon's own `ChapterRecognitionTest` (the port
// source), plus a few shaped like the web-novel titles our plugins
// actually see. Keeping upstream's cases verbatim is the point: they
// encode years of real scanlation/web-novel title formats, and they are
// how we'd notice a divergence if the port drifts.

import 'package:flutter_test/flutter_test.dart';
import 'package:novel/core/utils/chapter_number.dart';

void main() {
  double n(String title, String chapter, {double? known}) =>
      parseChapterNumber(title, chapter, known: known);

  group('a number the plugin already reported wins', () {
    test('is returned untouched', () {
      expect(n('Novel', 'Chapter 5', known: 99.0), 99.0);
    });

    test('-2 is a real value upstream treats as known', () {
      expect(n('Novel', 'Chapter 5', known: -2.0), -2.0);
    });

    test('-1 means unknown, so the name is parsed instead', () {
      expect(n('Novel', 'Chapter 5', known: -1.0), 5.0);
    });
  });

  group('basic extraction', () {
    test('plain trailing number', () {
      expect(n('Bleach', 'Bleach 567: Down With Snowwhite'), 567.0);
    });

    test('Ch. prefix wins over an earlier volume number', () {
      expect(
        n(
          'Mokushiroku Alice',
          'Mokushiroku Alice Vol.1 Ch. 4: Misrepresentation',
        ),
        4.0,
      );
    });

    test('volume / version / season noise is discarded', () {
      expect(
        n('Prison School', 'Prison School 12 v.1 vol004 version1243'),
        12.0,
      );
    });

    test('the series name is removed before looking for digits', () {
      // Without stripping the title, "1000" would win.
      expect(n('Reborn 1000 Times', 'Reborn 1000 Times - Chapter 4'), 4.0);
    });

    test('decimal chapters survive', () {
      expect(n('Novel', 'Chapter 12.5'), 12.5);
    });

    test('comma and hyphen act as decimal separators', () {
      expect(n('Novel', 'Chapter 12,5'), 12.5);
      expect(n('Novel', 'Chapter 12-5'), 12.5);
    });
  });

  group('named side-chapters sort under the next whole chapter', () {
    test('extra / omake / special have a fixed relative order', () {
      final extra = n('Novel', 'Chapter 12 extra');
      final omake = n('Novel', 'Chapter 12 omake');
      final special = n('Novel', 'Chapter 12 special');

      expect(extra, closeTo(12.99, 1e-9));
      expect(omake, closeTo(12.98, 1e-9));
      expect(special, closeTo(12.97, 1e-9));

      // All three land after chapter 12 and before chapter 13 — which is
      // the whole reason for the fractional encoding.
      for (final v in [extra, omake, special]) {
        expect(v, greaterThan(12.0));
        expect(v, lessThan(13.0));
      }
      expect(special, lessThan(omake));
      expect(omake, lessThan(extra));
    });

    test('a single alpha suffix maps a..i to .1..9', () {
      expect(n('Novel', 'Chapter 12a'), closeTo(12.1, 1e-9));
      expect(n('Novel', 'Chapter 12b'), closeTo(12.2, 1e-9));
      expect(n('Novel', 'Chapter 12i'), closeTo(12.9, 1e-9));
    });

    test('a suffix past i would overflow, so it contributes nothing', () {
      expect(n('Novel', 'Chapter 12j'), 12.0);
      expect(n('Novel', 'Chapter 12z'), 12.0);
    });
  });

  group('no number available', () {
    test('returns the unknown sentinel, not zero', () {
      // Distinguishable from a real chapter zero — which is the reason
      // the sentinel is negative rather than 0.
      expect(n('Novel', 'Prologue'), kUnknownChapterNumber);
      expect(n('Novel', 'Epilogue'), kUnknownChapterNumber);
      expect(n('Novel', ''), kUnknownChapterNumber);
      expect(n('Novel', 'Chapter 0'), 0.0);
    });

    test('an empty title does not break the strip step', () {
      expect(n('', 'Chapter 7'), 7.0);
    });
  });

  group('deviations from upstream (pinned deliberately)', () {
    // Upstream returns 2.0 for all three of these — its volume-stripper
    // allows only ONE separator character, and its chapter marker is the
    // literal "ch." Both are common in web-novel titles, so both were
    // widened. If a future sync with Mihon reverts either, these fail.
    test('a spelled-out marker after a spaced volume', () {
      expect(n('Novel', 'Vol. 2 Chapter 15.5'), 15.5);
      expect(n('Novel', 'Volume 2 Chapter 15'), 15.0);
      expect(n('Novel', 'Season 2 Episode 15'), 15.0);
    });

    test('upstream forms still resolve the same way', () {
      expect(n('Novel', 'Vol.1 Ch. 4'), 4.0);
      expect(n('Novel', 'v.1 vol004 12'), 12.0);
    });

    test('the widened marker does not fire without digits', () {
      // "Epilogue" starts with a word-boundary "ep" — it must not be
      // read as episode-something.
      expect(n('Novel', 'Epilogue'), kUnknownChapterNumber);
      expect(n('Novel', 'Character sheet'), kUnknownChapterNumber);
    });
  });

  group('shapes our own sources produce', () {
    test('Arabic chapter titles with Western digits', () {
      expect(n('رواية', 'الفصل 42'), 42.0);
    });

    test('a title that is only a number', () {
      expect(n('Novel', '88'), 88.0);
    });

    test('leading zeroes are not treated as octal or lost', () {
      expect(n('Novel', 'Chapter 007'), 7.0);
    });

    test('parsing is stable across repeated calls', () {
      for (var i = 0; i < 3; i++) {
        expect(n('Novel', 'Vol. 2 Chapter 15.5'), 15.5);
      }
    });
  });
}
