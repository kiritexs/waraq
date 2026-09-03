// Images inside a prose chapter.
//
// Novels are text that OCCASIONALLY carries a picture — a map, an
// illustration, a character sheet. That is a different thing from
// `novels.isManga`, where images ARE the chapter; nothing here touches
// that.
//
// Before this, `img` appeared in no list in the parser: not a block tag,
// so it broke nothing, and not dropped, so it was walked — and an
// `<img>` has no text children, so it contributed exactly nothing. The
// picture vanished with no gap and no placeholder, which is the worst
// possible outcome: content missing with no evidence it was ever there.

import 'package:flutter_test/flutter_test.dart';

import 'package:novel/core/utils/chapter_body.dart';

List<RichParagraph> parse(String html) => richParagraphsFromHtml(html);

void main() {
  group('an image survives the parse', () {
    test('at all', () {
      final out = parse('<p>Before</p><img src="a.png"><p>After</p>');
      final images = [
        for (final p in out)
          for (final t in p)
            if (t.isImage) t,
      ];
      expect(images, hasLength(1), reason: 'the image was dropped');
      expect(images.single.imageUrl, 'a.png');
    });

    test('as a paragraph of its own, between the prose', () {
      final out = parse('<p>Before</p><img src="a.png"><p>After</p>');
      expect(out, hasLength(3));
      expect(out[0].single.text, 'Before');
      expect(out[1].single.isImage, isTrue);
      expect(out[2].single.text, 'After');
    });

    test('even when it is the entire chapter', () {
      final out = parse('<img src="only.png">');
      expect(out, hasLength(1));
      expect(out.single.single.imageUrl, 'only.png');
    });

    test('wrapped in a paragraph, as sites usually write it', () {
      final out = parse('<p><img src="a.png"></p>');
      final images = [
        for (final p in out)
          for (final t in p)
            if (t.isImage) t,
      ];
      expect(images, hasLength(1));
    });
  });

  group('two images in a row stay two', () {
    test('adjacent images are not merged into one', () {
      // Both are plain-styled and carry no text, so an unqualified
      // same-style merge concatenates them and keeps only the first
      // URL — one picture where the author put two.
      final out = parse('<img src="a.png"><img src="b.png">');
      final urls = [
        for (final p in out)
          for (final t in p)
            if (t.isImage) t.imageUrl,
      ];
      expect(urls, ['a.png', 'b.png']);
    });

    test('an image does not swallow the text beside it', () {
      final out = parse('<p><img src="a.png">A caption</p>');
      final texts = [
        for (final p in out)
          for (final t in p)
            if (!t.isImage && t.text.isNotEmpty) t.text,
      ];
      expect(texts, ['A caption']);
    });
  });

  group('the src a lazy-loading site actually means', () {
    test('data-src wins over a placeholder src', () {
      // Lazy loaders put a 1px spacer in `src` and the real file in
      // `data-src`. Reading `src` first gets a chapter of grey squares.
      final out = parse('<img src="spacer.gif" data-src="real.jpg">');
      expect(out.single.single.imageUrl, 'real.jpg');
    });

    test('data-original is honoured too', () {
      final out = parse('<img src="spacer.gif" data-original="real.jpg">');
      expect(out.single.single.imageUrl, 'real.jpg');
    });

    test('a plain src still works', () {
      expect(parse('<img src="a.png">').single.single.imageUrl, 'a.png');
    });

    test('an img with no usable source is skipped, not rendered empty', () {
      expect(parse('<img alt="broken">'), isEmpty);
    });
  });

  group('the alt text is kept', () {
    test('because it is the only description of what is missing', () {
      final out = parse('<img src="a.png" alt="A map of the kingdom">');
      expect(out.single.single.imageAlt, 'A map of the kingdom');
    });
  });

  group('prose is unaffected', () {
    test('a chapter with no images parses exactly as before', () {
      final out = parse('<p>One</p><p><b>Two</b></p>');
      expect(out, hasLength(2));
      expect(out[0].single.text, 'One');
      expect(out[1].single.text, 'Two');
      expect(out[1].single.bold, isTrue);
      expect(out.every((p) => p.every((t) => !t.isImage)), isTrue);
    });
  });
}
