// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Reading chapter numbers out of chapter titles, as web-novel sources
// write them — English and Arabic.

import 'package:flutter_test/flutter_test.dart';
import 'package:novel/core/utils/chapter_number.dart';

double n(String name, {String novel = 'Some Novel', double? known}) =>
    parseChapterNumber(novel, name, known: known);

void main() {
  group('a number the source reported', () {
    test('is used as it is', () {
      expect(n('Chapter 9', known: 4), 4);
      expect(n('Prologue', known: 0), 0);
    });

    test('a negative one means "none": the title is read instead', () {
      expect(n('Chapter 9', known: -1), 9);
    });
  });

  group('English titles', () {
    test('the number after the chapter word', () {
      expect(n('Chapter 14'), 14);
      expect(n('Chapter 14: The Gate Opens'), 14);
      expect(n('Ch. 7 - Rain'), 7);
      expect(n('ch7'), 7);
      expect(n('Episode 31'), 31);
      expect(n('#205 The Duel'), 205);
    });

    test('a volume, season or arc number never wins', () {
      expect(n('Vol. 2 Chapter 14'), 14);
      expect(n('Volume 3 - Ch. 1'), 1);
      expect(n('Season 2 Episode 5'), 5);
      expect(n('Book 4, Chapter 22'), 22);
      expect(n('Arc 3: 118 The Siege'), 118);
    });

    test('a version number never wins', () {
      expect(n('v2 Chapter 10'), 10);
      expect(n('(version 3) Chapter 6'), 6);
    });

    test('with no chapter word, the first free number', () {
      expect(n('118 - The Siege'), 118);
      expect(n('The Siege 118'), 118);
    });

    test('decimals, letters and parts make sub-chapters', () {
      expect(n('Chapter 12.5'), 12.5);
      expect(n('Chapter 12a'), 12.1);
      expect(n('Chapter 12b'), 12.2);
      expect(n('Chapter 12 Part 2'), 12.2);
      expect(n('Chapter 12 (Part III)'), 12.3);
    });

    test('an ordinal suffix is not a sub-chapter', () {
      expect(n('The 12th Chapter'), 12);
    });

    test('extras and side stories sort right after their chapter', () {
      expect(n('Chapter 12 Extra'), 12.99);
      expect(n('Chapter 40 - Side Story'), 40.99);
      expect(n('Chapter 3 special'), 3.99);
    });

    test("the novel's own title is never read as the chapter", () {
      expect(n('Reborn 1000 Times - Chapter 4', novel: 'Reborn 1000 Times'), 4);
      expect(n('Level 99 Hero 15', novel: 'Level 99 Hero'), 15);
    });
  });

  group('Arabic titles', () {
    test('al-fasl and al-halqa, with Western or Arabic-Indic digits', () {
      expect(n('\u0627\u0644\u0641\u0635\u0644 12'), 12);
      expect(
        n(
          '\u0627\u0644\u0641\u0635\u0644 \u0661\u0662 - \u0627\u0644\u0628\u062F\u0627\u064A\u0629',
        ),
        12,
      );
      expect(n('\u0641\u0635\u0644 \u0663\u0664'), 34);
      expect(n('\u0627\u0644\u062D\u0644\u0642\u0629 7'), 7);
    });

    test('a volume (al-mujallad / al-juz\') never wins', () {
      expect(
        n(
          '\u0627\u0644\u0645\u062C\u0644\u062F 2 \u0627\u0644\u0641\u0635\u0644 15',
        ),
        15,
      );
      expect(
        n(
          '\u0627\u0644\u062C\u0632\u0621 \u0663 - \u0627\u0644\u0641\u0635\u0644 \u0664',
        ),
        4,
      );
    });

    test('decimals with either separator', () {
      expect(n('\u0627\u0644\u0641\u0635\u0644 12.5'), 12.5);
      expect(
        n('\u0627\u0644\u0641\u0635\u0644 \u0661\u0662\u066B\u0665'),
        12.5,
      );
    });

    test('a side chapter sorts after its chapter', () {
      expect(
        n('\u0627\u0644\u0641\u0635\u0644 20 - \u062C\u0627\u0646\u0628\u064A'),
        20.99,
      );
    });

    test('a Persian-digit title reads too', () {
      expect(n('\u0641\u0635\u0644 \u06F2\u06F8'), 28);
    });
  });

  group('no number', () {
    test('a title with no digits at all', () {
      expect(n('Prologue'), kUnknownChapterNumber);
      expect(
        n('\u0627\u0644\u0641\u0635\u0644 \u0627\u0644\u0623\u0648\u0644'),
        kUnknownChapterNumber,
      );
      expect(n(''), kUnknownChapterNumber);
    });

    test('only a volume number', () {
      expect(n('Volume 2 Afterword'), kUnknownChapterNumber);
    });
  });
}
