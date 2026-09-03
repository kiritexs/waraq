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

    test('srcset is read when nothing else is there', () {
      // Plain HTML5, and what WordPress emits by default — several of
      // the sites these plugins target run WordPress.
      final out = parse(
        '<img srcset="https://x.test/a-1x.png 1x, https://x.test/a-2x.png 2x">',
      );
      expect(out.single.single.imageUrl, 'https://x.test/a-1x.png');
    });

    test('data-lazy-src is read', () {
      // WP Rocket / a3 Lazy Load, ubiquitous on the Madara and
      // LightNovelWP themes these plugins scrape.
      final out = parse('<img src="spacer.gif" data-lazy-src="real.png">');
      expect(out.single.single.imageUrl, 'real.png');
    });

    test('an img with NO usable source still leaves a marker', () {
      // This previously asserted the opposite — that the tag was
      // silently dropped — which enshrined the exact bug the feature
      // exists to fix. An unusable image must still say something was
      // here; the reader renders the alt.
      final out = parse('<img alt="broken">');
      expect(out, hasLength(1));
      expect(out.single.single.isImage, isTrue);
      expect(out.single.single.imageAlt, 'broken');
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

  group('serialising to plain text keeps them', () {
    test('an image is not deleted by the downloader path', () {
      // `paragraphsFromChapterBody` is what the DOWNLOADER writes from.
      // It flattened each paragraph to its text and dropped the empties,
      // and an image token has no text — so downloading a chapter
      // silently destroyed its pictures.
      final out = paragraphsFromChapterBody({
        'html': '<p>Before</p><img src="https://x.test/map.png" alt="A map">'
            '<p>After</p>',
      });
      expect(out, hasLength(3), reason: 'the image paragraph was deleted');
      expect(out[1], '![A map](https://x.test/map.png)');
    });

    test('the marker round-trips back into an image', () {
      // A downloaded chapter returns as flat text, so the marker has to
      // become an image again rather than showing a literal line.
      final back = richParagraphsFromChapterBody({
        'text': 'Before\n\n![A map](https://x.test/map.png)\n\nAfter',
      });
      expect(back, hasLength(3));
      expect(back[1].single.isImage, isTrue);
      expect(back[1].single.imageUrl, 'https://x.test/map.png');
      expect(back[1].single.imageAlt, 'A map');
    });

    test('ordinary prose is never mistaken for a marker', () {
      final back = richParagraphsFromChapterBody({
        'text': 'He shouted "look!" and pointed (over there)',
      });
      expect(back.single.single.isImage, isFalse);
    });
  });
}
