// SPDX-License-Identifier: Apache-2.0
// Ported from Mihon (https://github.com/mihonapp/mihon),
// domain/src/main/java/tachiyomi/domain/chapter/service/ChapterRecognition.kt.
// Copyright © 2015 Javier Tomás
// Copyright © 2024 Mihon Open Source Project
// Licensed under the Apache License, Version 2.0; see
// LICENSES/Apache-2.0.txt. This file stays under that licence, not
// Waraq's (LICENSE, Section 5).
// Changed by Kiritex, 2026: translated from Kotlin to Dart and adapted
// to Waraq, as described below.
//
// Pulls a chapter NUMBER out of a chapter title.
//
// WHY THIS EXISTS
// ---------------
// `chapters.chapterNumber` is nullable and filled from whatever the
// plugin reports — and most plugins report nothing, because most sites
// don't expose a number separately from the title. Without a number:
// "sort by chapter number" falls back to source order (wrong whenever a
// source lists newest-first or reorders), "mark previous as read" can't
// know what "previous" means, and duplicate chapters can't be detected.
//
// So we derive it. This is a port of Mihon's `ChapterRecognition`
// (tachiyomi/domain/chapter/service), which is the most battle-tested
// version of this heuristic in the ecosystem — it has absorbed years of
// real-world scanlation and web-novel title formats. Kept deliberately
// faithful to the original, including its ordering, so upstream fixes
// stay easy to follow.
//
// The interesting cases it handles:
//   "Vol.1 Ch. 4: Misrepresentation"  -> 4     (explicit Ch. wins)
//   "Bleach 567: Down With Snowwhite" -> 567
//   "Prison School 12 v.1 volume64"   -> 12    (volume noise stripped)
//   "Chapter 12.5"                    -> 12.5
//   "Chapter 12 extra"                -> 12.99 (extra/omake/special
//   "Chapter 12 omake"                -> 12.98  sort AFTER the chapter
//   "Chapter 12 special"              -> 12.97  they belong to)
//   "Chapter 12a"                     -> 12.1  (a..i -> .1...9)
//
// Returns -1.0 when no number can be found — the same sentinel Mihon
// uses, so callers can distinguish "unnumbered" from "chapter zero".

/// A bare number with an optional decimal and an optional alpha suffix:
/// `12`, `12.5`, `12a`, `12.5b`.
const String _numberPattern = r'([0-9]+)(\.[0-9]+)?(\.?[a-z]+)?';

/// An explicit chapter marker — the strongest signal, so it wins over
/// any other number in the string.
///
/// DEVIATION FROM UPSTREAM: Mihon matches only a literal `ch.`
/// (`(?<=ch\.) *`). Web-novel sources routinely spell it out —
/// "Vol. 2 Chapter 15.5" — and against upstream's pattern that whole
/// title resolves to **2**, the volume number. Accepting the spelled-out
/// forms costs nothing: each alternative is anchored on a word boundary
/// and still requires digits right after, so "Epilogue" and
/// "Bleach 567" are unaffected.
final RegExp _basic = RegExp(
  r'\b(?:chapter|episode|ch|ep)[.\s]*' + _numberPattern,
);

final RegExp _number = RegExp(_numberPattern);

/// Volume / season / version markers, which carry numbers that are NOT
/// the chapter number: `v.1`, `vol004`, `version1243`, `season2`.
///
/// DEVIATION FROM UPSTREAM: Mihon allows a single separator character
/// (`[^a-z]?`), so `vol.1` is stripped but `vol. 2` — dot AND space — is
/// not, and the stray `2` then wins. Widened to two separators, and
/// `volume` added to the alternation (upstream lists `vol` but not the
/// spelled-out word). Alternatives are ordered longest-first so a match
/// does not depend on backtracking order.
final RegExp _unwanted = RegExp(
  r'\b(?:version|volume|season|vol|ver|v|s)[^a-z0-9]{0,2}[0-9]+',
);

/// Glues a trailing qualifier onto its number so the alpha branch can
/// see it: `12 special` -> `12special`.
final RegExp _unwantedWhitespace = RegExp(r'\s(?=extra|special|omake)');

/// Sentinel for "no number could be determined".
const double kUnknownChapterNumber = -1.0;

/// Derives a chapter number from [chapterName].
///
/// [novelTitle] is removed from the name first — a title like
/// "Reborn 1000 Times" inside "Reborn 1000 Times - Chapter 4" would
/// otherwise win as the first number found.
///
/// [known] short-circuits when the plugin already told us the number.
/// Mihon's guard is preserved verbatim: `-2.0` is a real (if odd)
/// value, anything above `-1.0` is real, and everything else is treated
/// as absent.
double parseChapterNumber(
  String novelTitle,
  String chapterName, {
  double? known,
}) {
  if (known != null && (known == -2.0 || known > -1.0)) return known;

  final cleaned = chapterName
      .toLowerCase()
      .replaceAll(novelTitle.toLowerCase(), '')
      .trim()
      // Commas and hyphens act as decimal separators in the wild
      // ("Chapter 12,5", "Chapter 12-5").
      .replaceAll(',', '.')
      .replaceAll('-', '.')
      .replaceAll(_unwantedWhitespace, '');

  final matches = _number.allMatches(cleaned).toList();
  if (matches.isEmpty) return known ?? kUnknownChapterNumber;

  if (matches.length > 1) {
    // More than one number: strip the volume/season noise, then prefer
    // an explicit `ch.` marker before falling back to the first number
    // that survives (the first one may itself have been the noise).
    final stripped = cleaned.replaceAll(_unwanted, '');
    final basic = _basic.firstMatch(stripped);
    if (basic != null) return _fromMatch(basic);
    final first = _number.firstMatch(stripped);
    if (first != null) return _fromMatch(first);
  }

  return _fromMatch(matches.first);
}

double _fromMatch(RegExpMatch match) {
  final initial = double.tryParse(match.group(1) ?? '');
  if (initial == null) return kUnknownChapterNumber;
  return initial + _decimalPart(match.group(2), match.group(3));
}

/// Resolves the fractional part from either the numeric decimal group
/// or the alpha suffix.
double _decimalPart(String? decimal, String? alpha) {
  if (decimal != null && decimal.isNotEmpty) {
    return double.tryParse(decimal) ?? 0.0;
  }
  if (alpha == null || alpha.isEmpty) return 0.0;

  // Named side-chapters sort just under the next whole chapter, and in
  // a fixed order relative to each other.
  if (alpha.contains('extra')) return 0.99;
  if (alpha.contains('omake')) return 0.98;
  if (alpha.contains('special')) return 0.97;

  final trimmed = alpha.replaceFirst(RegExp(r'^\.+'), '');
  if (trimmed.length != 1) return 0.0;
  return _alphaSuffix(trimmed.codeUnitAt(0));
}

/// `a` -> .1, `b` -> .2 … `i` -> .9. Anything at or past `j` would
/// overflow into the next whole chapter, so it contributes nothing.
double _alphaSuffix(int codeUnit) {
  final n = codeUnit - ('a'.codeUnitAt(0) - 1);
  if (n < 1 || n >= 10) return 0.0;
  return n / 10.0;
}
