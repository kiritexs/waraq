// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Rich (styled) chapter bodies.
//
// The single most important property here is NEGATIVE: a plugin that
// doesn't send `html` must behave exactly as it did before this feature
// existed. Rendering is the reading surface — a regression there is the
// app being broken, not a feature being imperfect. Every "fallback"
// test below exists to pin that.
//
// After that: prose must survive markup we don't understand, and it must
// survive markup that is outright broken.

import 'package:flutter_test/flutter_test.dart';
import 'package:novel/core/utils/chapter_body.dart';

/// Test-local adapters back to the pre-blocks shape.
///
/// This file is about TEXT styling — bold, links, whitespace, merging —
/// and none of those assertions changed when chapters gained image
/// blocks. Rather than rewrite twenty-five of them to unwrap a
/// `TextBlock`, unwrap once here. Image blocks are dropped on purpose:
/// they are covered in `chapter_images_test.dart`.
List<RichParagraph> richParagraphsFromHtml(String markup) => [
  for (final b in chapterBlocksFromHtml(markup))
    if (b is TextBlock) b.tokens,
];

List<RichParagraph> richParagraphsFromChapterBody(Map<String, dynamic> raw) => [
  for (final b in chapterBlocksFromChapterBody(raw))
    if (b is TextBlock) b.tokens,
];

void main() {
  /// Flattens to `['plain text', ...]` for readability in expectations.
  List<String> flat(List<RichParagraph> paras) => [
    for (final p in paras) p.map((t) => t.text).join(),
  ];

  group('plain plugins are untouched', () {
    test('paragraphs pass through as single plain tokens', () {
      final rich = richParagraphsFromChapterBody({
        'paragraphs': ['One.', 'Two.'],
      });
      expect(flat(rich), ['One.', 'Two.']);
      expect(rich.every((p) => p.single.isPlain), isTrue);
    });

    test('text splits on blank lines exactly as before', () {
      const raw = {'text': 'One.\n\nTwo.'};
      expect(paragraphsFromChapterBody(raw), ['One.', 'Two.']);
      expect(flat(richParagraphsFromChapterBody(raw)), ['One.', 'Two.']);
    });

    test('angle brackets in prose are NOT treated as markup', () {
      // The reason `html` is a separate field rather than sniffed: this
      // sentence is valid prose and must not lose "y".
      const raw = {
        'paragraphs': ['The rule is simple: if x < y then run.'],
      };
      expect(flat(richParagraphsFromChapterBody(raw)), [
        'The rule is simple: if x < y then run.',
      ]);
    });

    test('an empty body yields nothing, not a blank paragraph', () {
      expect(richParagraphsFromChapterBody(const {}), isEmpty);
      expect(richParagraphsFromChapterBody(const {'text': ''}), isEmpty);
      expect(
        richParagraphsFromChapterBody(const {'paragraphs': <String>[]}),
        isEmpty,
      );
    });
  });

  group('html is parsed into styled runs', () {
    test('emphasis is preserved', () {
      final rich = richParagraphsFromChapterBody({
        'html': '<p>He said <em>run</em> and she <strong>ran</strong>.</p>',
      });
      expect(rich, hasLength(1));
      expect(flat(rich), ['He said run and she ran.']);
      final italic = rich.single.firstWhere((t) => t.italic);
      final bold = rich.single.firstWhere((t) => t.bold);
      expect(italic.text, 'run');
      expect(bold.text, 'ran');
    });

    test('every emphasis synonym maps to the same flag', () {
      // Each pair is separated so merging can't fuse them — `<s>` and
      // `<del>` mean the same thing, so side by side they would
      // (correctly) become one run and there would be nothing to
      // distinguish. See the merging test below for that behaviour.
      InlineToken only(String markup) =>
          richParagraphsFromHtml('<p>$markup</p>').single.single;

      expect(only('<b>x</b>').bold, isTrue);
      expect(only('<strong>x</strong>').bold, isTrue);
      expect(only('<i>x</i>').italic, isTrue);
      expect(only('<em>x</em>').italic, isTrue);
      expect(only('<u>x</u>').underline, isTrue);
      expect(only('<ins>x</ins>').underline, isTrue);
      expect(only('<s>x</s>').strike, isTrue);
      expect(only('<del>x</del>').strike, isTrue);
      expect(only('<strike>x</strike>').strike, isTrue);
    });

    test('adjacent synonyms of one style merge into a single run', () {
      // `<s>` and `<del>` are the same style, so two of them side by
      // side is one run — not two identical ones for the engine to lay
      // out separately.
      final rich = richParagraphsFromHtml('<p><s>de</s><del>leted</del></p>');
      expect(rich.single, hasLength(1));
      expect(rich.single.single.text, 'deleted');
      expect(rich.single.single.strike, isTrue);
    });

    test('nested styles combine rather than replace', () {
      final rich = richParagraphsFromHtml('<p><b>bold <i>both</i></b></p>');
      final both = rich.single.firstWhere((t) => t.text == 'both');
      expect(both.bold, isTrue);
      expect(both.italic, isTrue);
    });

    test('links keep their target', () {
      final rich = richParagraphsFromHtml(
        '<p>See <a href="/notes">the notes</a>.</p>',
      );
      final link = rich.single.firstWhere((t) => t.href != null);
      expect(link.text, 'the notes');
      expect(link.href, '/notes');
    });

    test('block tags and <br> each start a new paragraph', () {
      expect(flat(richParagraphsFromHtml('<p>One.</p><p>Two.</p>')), [
        'One.',
        'Two.',
      ]);
      expect(flat(richParagraphsFromHtml('One.<br>Two.')), ['One.', 'Two.']);
      expect(
        flat(
          richParagraphsFromHtml(
            '<div>One.</div><blockquote>Two.</blockquote>',
          ),
        ),
        ['One.', 'Two.'],
      );
    });

    test('source indentation does not leak into the prose', () {
      final rich = richParagraphsFromHtml('''
        <p>
          The hammer
          fell.
        </p>
      ''');
      expect(flat(rich), ['The hammer fell.']);
    });

    test('identically-styled runs are merged', () {
      // Scraped markup nests spans heavily; without merging one
      // paragraph becomes dozens of TextSpans for the engine to lay out.
      final rich = richParagraphsFromHtml(
        '<p><span>a</span><span>b</span><span>c</span></p>',
      );
      expect(rich.single, hasLength(1));
      expect(rich.single.single.text, 'abc');
    });
  });

  group('hostile or unknown markup degrades to readable prose', () {
    test('unknown tags keep their text, losing only the styling', () {
      final rich = richParagraphsFromHtml(
        '<p>Before <ruby>kanji</ruby> after.</p>',
      );
      expect(flat(rich), ['Before kanji after.']);
    });

    test('script and style content is dropped, not rendered', () {
      final rich = richParagraphsFromHtml(
        '<p>Real text.</p><script>alert(1)</script><style>p{color:red}</style>',
      );
      expect(flat(rich), ['Real text.']);
    });

    test('unclosed and malformed markup still yields the text', () {
      expect(flat(richParagraphsFromHtml('<p>One.<p>Two.')), ['One.', 'Two.']);
      expect(flat(richParagraphsFromHtml('<p><b>Bold never closed')), [
        'Bold never closed',
      ]);
    });

    test('markup that parses to nothing falls back to the plain fields', () {
      // A chapter must never render blank because a wrapper element was
      // empty — the plain body is still there and is what the user came
      // for.
      final rich = richParagraphsFromChapterBody({
        'html': '<div></div>',
        'paragraphs': ['The real body.'],
      });
      expect(flat(rich), ['The real body.']);
    });

    test('entities are decoded', () {
      final rich = richParagraphsFromHtml('<p>Tom &amp; Jerry &mdash; ok</p>');
      expect(flat(rich).single, contains('Tom & Jerry'));
    });
  });

  group('download and reader agree', () {
    // These two feed different surfaces (file on disk vs. screen). If
    // they ever disagree, an exported chapter stops matching the one
    // that was read — the exact bug the single-implementation rule in
    // this file's header exists to prevent.
    test('flattened rich text equals the plain-text extraction', () {
      const raw = {
        'html': '<p>He said <em>run</em>.</p><p>She <b>ran</b>.</p>',
      };
      final plain = paragraphsFromChapterBody(raw);
      final rich = flat(richParagraphsFromChapterBody(raw));
      expect(plain, rich);
      expect(plain, ['He said run.', 'She ran.']);
    });
  });
}
