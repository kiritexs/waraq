// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Locale-agnostic text normalization for LOCAL substring search — the
// Library search, Browse → Extensions search, and the chapter search.
//
// Plain `toLowerCase().contains()` only helps Latin scripts. Arabic queries
// fail when the stored title carries diacritics (tashkeel) or a different
// orthographic form of the same letter than the user typed. [normalizeForSearch]
// folds those away so a query matches however it's written:
//   - lowercases (Latin);
//   - strips Arabic diacritics (harakat / tanwin / shadda / sukun / madda /
//     superscript alef …) and the tatweel/kashida (ـ);
//   - unifies letter forms: أ إ آ ٱ → ا, ى ی ئ → ي, ؤ → و, ة → ه, ک → ك;
//   - maps Arabic-Indic + Persian digits (٠-٩ ۰-۹) to ASCII 0-9.
//
// IMPORTANT: this is ONLY for LOCAL matching against already-fetched data.
// A query sent to a plugin's `search()` (Global search / Source detail) is
// passed through RAW — the source does its own matching on the live site and
// may need the original characters.

/// Folds [input] to a canonical form for accent/diacritic-insensitive,
/// case-insensitive substring search. See the file header for the rules.
String normalizeForSearch(String input) {
  final lower = input.toLowerCase();
  final out = StringBuffer();
  for (final c in lower.runes) {
    if (_isStrippable(c)) continue;
    out.writeCharCode(_fold(c));
  }
  return out.toString().trim();
}

/// Combining Arabic marks + tatweel that carry no search meaning.
bool _isStrippable(int c) {
  return (c >= 0x064B && c <= 0x065F) || // harakat, tanwin, shadda, sukun, …
      c == 0x0670 || // superscript alef
      c == 0x0640; // tatweel / kashida
}

/// Maps a base code point to its search-canonical form.
int _fold(int c) {
  // Arabic-Indic (٠-٩) and Extended/Persian (۰-۹) digits → ASCII 0-9.
  if (c >= 0x0660 && c <= 0x0669) return c - 0x0660 + 0x30;
  if (c >= 0x06F0 && c <= 0x06F9) return c - 0x06F0 + 0x30;
  switch (c) {
    case 0x0622: // آ  alef with madda
    case 0x0623: // أ  alef with hamza above
    case 0x0625: // إ  alef with hamza below
    case 0x0671: // ٱ  alef wasla
      return 0x0627; // ا
    case 0x0649: // ى  alef maksura
    case 0x06CC: // ی  farsi yeh
    case 0x0626: // ئ  yeh with hamza
      return 0x064A; // ي
    case 0x0624: // ؤ  waw with hamza
      return 0x0648; // و
    case 0x0629: // ة  teh marbuta
      return 0x0647; // ه
    case 0x06A9: // ک  keheh (farsi kaf)
      return 0x0643; // ك
    default:
      return c;
  }
}
