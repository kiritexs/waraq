// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// How wide a character of this chapter's text actually is.
//
// The reader caps its column in CHARACTERS per line (ReaderTextWidth),
// and turned that into pixels with half an em per character — a fair
// estimate for Latin body text, but Arabic letters run narrower, so the
// "normal" 70-character column held about 95 Arabic characters per line.
// Measuring the chapter's own words in the font they are drawn with
// makes the count right for whatever script and font the page has.
// (UI/UX batch 2, decision 1.)

import 'package:material_ui/material_ui.dart';

import '../../../core/settings/app_settings_service.dart';

/// Characters measured: enough for a stable average, cheap to lay out.
const int _kSampleChars = 400;

/// Tests about other things (scroll anchoring, margins) pin the measure:
/// the test font draws every glyph a full em wide, which says nothing
/// about real text.
@visibleForTesting
double? debugGlyphEmOverride;

/// Average advance of one character (grapheme) of [paragraphs] drawn in
/// [style], as a fraction of the font size. Falls back to the half-em
/// estimate when there is nothing to measure; clamped to a sane range so
/// a stray run of wide glyphs can't blow the column up.
double measureGlyphEm({
  required List<String> paragraphs,
  required TextStyle style,
  required TextDirection direction,
}) {
  final pinned = debugGlyphEmOverride;
  if (pinned != null) return pinned;
  final fontSize = style.fontSize;
  if (fontSize == null || fontSize <= 0) return kReaderGlyphEm;
  final buffer = StringBuffer();
  for (final p in paragraphs) {
    if (buffer.length >= _kSampleChars) break;
    final trimmed = p.trim();
    // An illustration is a `![alt](url)` marker (chapter_body.dart), not
    // prose: measuring its URL would size an Arabic chapter by Latin.
    if (trimmed.isEmpty || trimmed.startsWith('![')) continue;
    if (buffer.isNotEmpty) buffer.write(' ');
    buffer.write(trimmed);
  }
  final sample = buffer.toString().characters.take(_kSampleChars).toString();
  final count = sample.characters.length;
  if (count < 20) return kReaderGlyphEm;
  final painter = TextPainter(
    text: TextSpan(text: sample, style: style),
    textDirection: direction,
    maxLines: 1,
  )..layout();
  final em = painter.width / (count * fontSize);
  painter.dispose();
  return em.clamp(0.3, 0.7);
}
