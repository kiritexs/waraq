// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Reads a chapter's NUMBER out of its title.
//
// Most sources report no number of their own, only a title such as
// "Vol. 2 Chapter 14: The Gate" or an Arabic "al-fasl 12 - ...". Without a number,
// sorting by chapter falls back to the source's order, "mark previous as
// read" has no "previous", and duplicates can't be spotted. So Waraq reads
// one from the title.
//
// How it reads a title:
//   1. Normalise it: lower case, Arabic-Indic and Persian digits as 0-9, and
//      the novel's own title taken out ("Reborn 1000 Times - Chapter 4"
//      must not read as 1000).
//   2. Split it into words and numbers ("12", "12.5", "12a").
//   3. A number right after a chapter word (chapter, ch, ep, #, and the
//      Arabic al-fasl, al-halqa…) is the chapter. Failing that, the first number that isn't
//      a volume's, a season's, a version's or a part's.
//   4. Refine it: a decimal stays (12.5); a letter makes a sub-chapter
//      (12a = 12.1); "part 2" after the chapter makes 12.2; an extra,
//      special or side story after it sorts just after it (12.99).
// Nothing found: [kUnknownChapterNumber].

/// "No number could be read."
const double kUnknownChapterNumber = -1.0;

/// The chapter number for [chapterName], a chapter of the novel titled
/// [novelTitle]. [known] is the number the source reported, used as it is
/// when it is a real one (zero or more).
double parseChapterNumber(
  String novelTitle,
  String chapterName, {
  double? known,
}) {
  if (known != null && known >= 0) return known;
  final tokens = _tokens(_normalise(chapterName, novelTitle));

  // 3. The number after a chapter word, else the first unclaimed number.
  int? at;
  for (var i = 0; i < tokens.length && at == null; i++) {
    final t = tokens[i];
    if (t.isWord && _chapterWords.contains(t.text)) {
      final next = i + 1 < tokens.length ? tokens[i + 1] : null;
      if (next != null && !next.isWord) at = i + 1;
    }
  }
  if (at == null) {
    for (var i = 0; i < tokens.length; i++) {
      if (tokens[i].isWord) continue;
      final before = i > 0 ? tokens[i - 1] : null;
      final claimed =
          before != null &&
          before.isWord &&
          (_volumeWords.contains(before.text) ||
              _versionWords.contains(before.text) ||
              _partWords.contains(before.text));
      if (!claimed) {
        at = i;
        break;
      }
    }
  }
  if (at == null) return kUnknownChapterNumber;

  // 4. Refine.
  final chapter = tokens[at];
  var value = chapter.whole.toDouble();
  if (chapter.fraction != null) {
    return double.parse('${chapter.whole}.${chapter.fraction}');
  }
  if (chapter.letter != null) {
    return value + _subChapter(chapter.letter!);
  }
  for (var i = at + 1; i < tokens.length && i <= at + 3; i++) {
    final t = tokens[i];
    if (!t.isWord) continue;
    if (_partWords.contains(t.text) && i + 1 < tokens.length) {
      final part = _partNumber(tokens[i + 1]);
      if (part != null) return value + part / 10;
    }
    if (_extraWords.contains(t.text)) return value + 0.99;
  }
  return value;
}

// ─── Words ──────────────────────────────────────────────────────────────

const _chapterWords = {
  'chapter', 'chap', 'chp', 'ch', 'c', 'episode', 'ep', '#', //
  '\u0627\u0644\u0641\u0635\u0644',
  '\u0641\u0635\u0644',
  '\u0627\u0644\u062D\u0644\u0642\u0629',
  '\u062D\u0644\u0642\u0629',
  '\u0627\u0644\u0641\u0635\u0648\u0644',
};

/// Numbers after these belong to a volume or a season, not a chapter.
/// (Arabic novels number their volumes with al-juz'.)
const _volumeWords = {
  'volume', 'vol', 'v', 'book', 'season', 's', 'arc', //
  '\u0627\u0644\u0645\u062C\u0644\u062F',
  '\u0645\u062C\u0644\u062F',
  '\u0627\u0644\u062C\u0632\u0621',
  '\u062C\u0632\u0621',
  '\u0627\u0644\u0643\u062A\u0627\u0628',
  '\u0627\u0644\u0645\u0648\u0633\u0645',
};

const _versionWords = {'version', 'ver'};

const _partWords = {'part', 'pt'};

const _extraWords = {
  'extra', 'special', 'omake', 'side', 'bonus', 'sidestory', //
  '\u0625\u0636\u0627\u0641\u064A',
  '\u0627\u0636\u0627\u0641\u064A',
  '\u062C\u0627\u0646\u0628\u064A',
  '\u062E\u0627\u0635',
};

// ─── Reading the text ───────────────────────────────────────────────────

String _normalise(String chapterName, String novelTitle) {
  var text = _westernDigits(chapterName.toLowerCase());
  final title = _westernDigits(novelTitle.toLowerCase()).trim();
  if (title.isNotEmpty) text = text.replaceAll(title, ' ');
  return text;
}

/// Arabic-Indic (U+0660-0669) and Persian (U+06F0-06F9) digits as 0-9;
/// the Arabic decimal separator (U+066B) as a point.
String _westernDigits(String s) {
  final out = StringBuffer();
  for (final unit in s.runes) {
    if (unit >= 0x0660 && unit <= 0x0669) {
      out.writeCharCode(0x30 + unit - 0x0660);
    } else if (unit >= 0x06F0 && unit <= 0x06F9) {
      out.writeCharCode(0x30 + unit - 0x06F0);
    } else if (unit == 0x066B) {
      out.write('.');
    } else {
      out.writeCharCode(unit);
    }
  }
  return out.toString();
}

/// A word or a number of the title.
class _Token {
  _Token.word(this.text) : whole = 0, fraction = null, letter = null;

  _Token.number(this.text, this.whole, this.fraction, this.letter);

  final String text;
  final int whole;

  /// The digits after a decimal point, as written ("5" in 12.5).
  final String? fraction;

  /// A letter written straight after the number ("a" in 12a).
  final String? letter;

  bool get isWord => text.isEmpty || !_digit.hasMatch(text[0]);
}

final _digit = RegExp(r'[0-9]');

/// Numbers (an optional decimal part, an optional single trailing letter
/// not followed by another), words in Latin or Arabic letters, and '#'.
final _tokenPattern = RegExp(
  r'([0-9]+)(?:\.([0-9]+))?([a-z](?![a-z]))?|[a-z\u0621-\u064A]+|#',
);

List<_Token> _tokens(String text) => [
  for (final m in _tokenPattern.allMatches(text))
    if (m.group(1) case final digits?)
      _Token.number(
        m.group(0)!,
        int.tryParse(digits) ?? 0,
        m.group(2),
        m.group(3),
      )
    else
      _Token.word(m.group(0)!),
];

/// 'a' → .1, 'b' → .2 … up to .9.
double _subChapter(String letter) {
  final index = letter.codeUnitAt(0) - 0x61 + 1;
  return index.clamp(1, 9) / 10;
}

/// A part number from 1 to 9, written in digits or Roman numerals.
int? _partNumber(_Token t) {
  if (!t.isWord) {
    return t.fraction == null && t.whole >= 1 && t.whole <= 9 ? t.whole : null;
  }
  const roman = ['i', 'ii', 'iii', 'iv', 'v', 'vi', 'vii', 'viii', 'ix'];
  final i = roman.indexOf(t.text);
  return i < 0 ? null : i + 1;
}
