// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Normalizes a plugin's `getChapter` result into paragraphs.
//
// Lives in core rather than inside the reader because THREE surfaces must
// agree on it: the reader (what you see), the downloader (what gets
// written to disk), and the export (what lands in the file you share).
// If any of them normalized differently, an exported chapter would not
// match the one you read — so there is exactly one implementation.
//
// Per the plugin contract a plugin returns ONE of:
//
// ```
// { paragraphs: ['...', '...'] }
// { text: 'Body with\n\nblank-line breaks.' }
// { html: '<p>Body with <em>emphasis</em>.</p>' }     // opt-in, newer
// ```
//
// Empty entries are dropped and whitespace trimmed.
//
// WHY `html` IS OPT-IN
// --------------------
// Plugins scrape with `p.text()`, which strips every tag — so emphasis,
// links and line breaks are lost at the PLUGIN layer, long before the
// reader sees anything. Recovering them therefore needs the plugin to
// say "here is markup", which is what the `html` field is for.
//
// Making it a SEPARATE FIELD rather than sniffing the existing ones is
// deliberate: prose legitimately contains `<` and `>` ("if x < y"), and
// a chapter that renders correctly today must not start losing text
// because a heuristic decided it looked like markup. A plugin that never
// sends `html` gets byte-identical output to before this existed.

import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html_parser;

/// One paragraph as plain text, with images preserved as markers rather
/// than dropped.
String _flattenBlock(ChapterBlock block) => switch (block) {
  TextBlock(:final tokens) => tokens.map((t) => t.text).join().trim(),
  // Markdown, because it is lossless (URL and alt both survive),
  // readable in a .txt somebody opens, and already meaningful here —
  // `.md` is a recognised local-chapter extension.
  ImageBlock(:final url, :final alt) =>
    '![${(alt ?? '').replaceAll(RegExp(r'[\[\]]'), '')}]($url)',
};

/// The source a lazy-loading site actually means.
///
/// `src` is checked LAST. Lazy loaders put a spacer or a 1 px gif there
/// and the real file in a data attribute, so reading `src` first yields
/// a chapter of grey squares. `srcset` is plain HTML5 and what WordPress
/// emits by default — several of the sites these plugins target run
/// WordPress with a lazy-load plugin, so between them these cover most
/// real markup.
String _imageSrc(dom.Element node) {
  for (final attr in const [
    'data-src',
    'data-original',
    'data-lazy-src',
    'data-cfsrc',
    'data-echo',
  ]) {
    final v = node.attributes[attr]?.trim() ?? '';
    if (v.isNotEmpty) return v;
  }
  final src = node.attributes['src']?.trim() ?? '';
  if (src.isNotEmpty) return src;
  // `srcset` is a comma-separated candidate list, each "<url> <descriptor>".
  // The first candidate is enough — the reader picks a width itself.
  final srcset = node.attributes['srcset']?.trim() ?? '';
  if (srcset.isNotEmpty) {
    final first = srcset.split(',').first.trim().split(RegExp(r'\s+')).first;
    if (first.isNotEmpty) return first;
  }
  return '';
}

/// A whole paragraph that is exactly one markdown image.
final RegExp _imageMarker = RegExp(r'^!\[([^\]]*)\]\(([^)]*)\)$');

/// Plain-text paragraphs — what the downloader writes and the reader
/// falls back to.
List<String> paragraphsFromChapterBody(Map<String, dynamic> raw) {
  // Flatten the rich form when present, so what gets downloaded and
  // exported is exactly the text that was read, just without styling.
  final markup = raw['html'];
  if (markup is String && markup.trim().isNotEmpty) {
    final flattened = [
      // This is the surface the DOWNLOADER writes from. It used to
      // flatten each paragraph to its text and drop the empties, and an
      // image carried no text — so downloading a chapter silently
      // destroyed its pictures, the exact failure image support exists
      // to end, one function above the fix.
      for (final block in chapterBlocksFromHtml(markup)) _flattenBlock(block),
    ].where((p) => p.isNotEmpty).toList();
    if (flattened.isNotEmpty) return flattened;
  }

  final paragraphs = raw['paragraphs'];
  if (paragraphs is List) {
    return paragraphs
        .map((p) => p?.toString().trim() ?? '')
        .where((p) => p.isNotEmpty)
        .toList();
  }
  final text = raw['text'];
  if (text is String && text.isNotEmpty) {
    return text
        .split(RegExp(r'\n\s*\n'))
        .map((p) => p.trim())
        .where((p) => p.isNotEmpty)
        .toList();
  }
  return const <String>[];
}

/// One styled run of text inside a paragraph.
///
/// Deliberately a FLAT list of runs rather than a tree: reader markup is
/// shallow in practice (bold inside a link at worst), and a flat model
/// maps straight onto `TextSpan` children with no recursive builder.
class InlineToken {
  const InlineToken(
    this.text, {
    this.bold = false,
    this.italic = false,
    this.underline = false,
    this.strike = false,
    this.href,
  });

  final String text;
  final bool bold;
  final bool italic;
  final bool underline;
  final bool strike;

  /// Link target as the source wrote it, or null for plain text.
  final String? href;

  bool get isPlain => !bold && !italic && !underline && !strike && href == null;

  InlineToken copyWith({String? text}) => InlineToken(
    text ?? this.text,
    bold: bold,
    italic: italic,
    underline: underline,
    strike: strike,
    href: href,
  );

  @override
  String toString() =>
      'InlineToken("$text"'
      '${bold ? ", b" : ""}${italic ? ", i" : ""}'
      '${underline ? ", u" : ""}${strike ? ", s" : ""}'
      '${href != null ? ", href=$href" : ""})';

  @override
  bool operator ==(Object other) =>
      other is InlineToken &&
      other.text == text &&
      other.bold == bold &&
      other.italic == italic &&
      other.underline == underline &&
      other.strike == strike &&
      other.href == href;

  @override
  int get hashCode => Object.hash(text, bold, italic, underline, strike, href);
}

/// A paragraph as a list of styled runs.
typedef RichParagraph = List<InlineToken>;

/// One element of a chapter: a paragraph of prose, or a picture.
///
/// SEALED, so every consumer is forced by the compiler to say what it
/// does with an image. The first version of image support made an image
/// an `InlineToken` with no text, which cost more than it saved:
/// `_mergeAndTrim` needed an exception to stop deleting textless runs,
/// `_sameStyle` needed one to stop merging two pictures into one, and
/// the reader had to SNIFF `tokens.length == 1 && tokens.single.isImage`
/// — an invariant only the parser upheld and nothing enforced. Worst of
/// all, the plain-text serialiser silently dropped images, because a
/// textless token flattens to nothing.
///
/// None of those are possible here: an image is not a run of text, so no
/// function that works on runs of text can be handed one.
///
/// Not `novels.isManga`. That is for chapters which ARE images,
/// page-based. This is prose that occasionally carries a map.
sealed class ChapterBlock {
  const ChapterBlock();
}

/// A paragraph of styled text.
final class TextBlock extends ChapterBlock {
  const TextBlock(this.tokens);

  final RichParagraph tokens;

  @override
  String toString() => 'TextBlock($tokens)';

  @override
  bool operator ==(Object other) =>
      other is TextBlock &&
      other.tokens.length == tokens.length &&
      List.generate(
        tokens.length,
        (i) => other.tokens[i] == tokens[i],
      ).every((e) => e);

  @override
  int get hashCode => Object.hashAll(tokens);
}

/// A picture the source placed between paragraphs.
final class ImageBlock extends ChapterBlock {
  const ImageBlock(this.url, {this.alt});

  /// As the source wrote it — may be relative, and may be EMPTY when the
  /// tag carried no usable source. Empty is kept rather than dropped so
  /// the reader can still say something was here; deleting it is the
  /// silent loss this whole model exists to prevent.
  final String url;

  /// The source's `alt` — the only description of what a reader who
  /// cannot see the picture is missing.
  final String? alt;

  @override
  String toString() => 'ImageBlock($url${alt != null ? ", alt=$alt" : ""})';

  @override
  bool operator ==(Object other) =>
      other is ImageBlock && other.url == url && other.alt == alt;

  @override
  int get hashCode => Object.hash(url, alt);
}

/// Rich paragraphs for [raw], falling back to unstyled runs when the
/// plugin sent plain text.
///
/// Always returns something renderable: a plugin that never adopts
/// `html` still gets exactly the paragraphs it always did, each as a
/// single plain token.
List<ChapterBlock> chapterBlocksFromChapterBody(Map<String, dynamic> raw) {
  final markup = raw['html'];
  if (markup is String && markup.trim().isNotEmpty) {
    final parsed = chapterBlocksFromHtml(markup);
    // Markup that yields nothing (a stray wrapper, an empty div) must
    // not blank the chapter — fall through to the plain fields.
    if (parsed.isNotEmpty) return parsed;
  }
  return [
    for (final p in paragraphsFromChapterBody(raw))
      // A downloaded chapter comes back as flat text, so the marker
      // written above has to become an image again — otherwise reading
      // offline shows a literal `![alt](url)` line, which is not silent
      // but is not right either.
      if (_imageMarker.firstMatch(p) case final m?)
        ImageBlock(m.group(2) ?? '', alt: m.group(1))
      else
        TextBlock([InlineToken(p)]),
  ];
}

/// Tags that start a new paragraph. Anything not listed keeps its TEXT
/// and merely drops its formatting, so an unexpected tag can never make
/// prose disappear.
const Set<String> _blockTags = {
  'p',
  'div',
  'section',
  'article',
  'blockquote',
  'li',
  'h1',
  'h2',
  'h3',
  'h4',
  'h5',
  'h6',
};

/// Markup plumbing whose text content is not prose. Including it would
/// dump JavaScript or CSS into the middle of a chapter.
const Set<String> _dropTags = {'script', 'style', 'noscript'};

/// Parses [markup] into paragraphs of styled runs.
List<ChapterBlock> chapterBlocksFromHtml(String markup) {
  final dom.DocumentFragment fragment;
  try {
    fragment = html_parser.parseFragment(markup);
  } catch (_) {
    // Malformed markup must degrade to "no rich content" so the caller
    // falls back to plain text — never to an exception on the reading
    // path.
    return const [];
  }

  final blocks = <ChapterBlock>[];
  var current = <InlineToken>[];

  void flush() {
    final merged = _mergeAndTrim(current);
    if (merged.isNotEmpty) blocks.add(TextBlock(merged));
    current = <InlineToken>[];
  }

  void walk(dom.Node node, InlineToken style) {
    if (node is dom.Text) {
      final text = _collapseWhitespace(node.text);
      if (text.isNotEmpty) current.add(style.copyWith(text: text));
      return;
    }
    if (node is! dom.Element) return;

    final tag = node.localName?.toLowerCase() ?? '';
    if (_dropTags.contains(tag)) return;
    if (tag == 'br') {
      flush();
      return;
    }
    if (tag == 'img') {
      // An image gets a paragraph of its own. It was previously in no
      // list at all: not a block tag so it broke nothing, not dropped so
      // it was walked — and an `<img>` has no text children, so it
      // contributed exactly nothing and the picture VANISHED with no
      // gap, no placeholder, and no way to know it had been there.
      //
      // `data-src` before `src`: lazy-loading sites put a placeholder
      // (or a 1px spacer) in `src` and the real file in `data-src`, so
      // reading `src` first gets a chapter of grey squares.
      // NO early return on an unusable source. Returning dropped the
      // tag with nothing left behind — the same silent vanish this
      // model exists to end, and a test once asserted it as correct. An
      // empty URL renders as the marker carrying `alt`: something was
      // here, and it could not be shown.
      flush();
      blocks.add(
        ImageBlock(_imageSrc(node), alt: node.attributes['alt']?.trim()),
      );
      return;
    }

    final isBlock = _blockTags.contains(tag);
    if (isBlock) flush();

    final next = InlineToken(
      '',
      bold: style.bold || tag == 'b' || tag == 'strong',
      italic: style.italic || tag == 'i' || tag == 'em' || tag == 'cite',
      underline: style.underline || tag == 'u' || tag == 'ins',
      strike: style.strike || tag == 's' || tag == 'del' || tag == 'strike',
      href: tag == 'a' ? (node.attributes['href'] ?? style.href) : style.href,
    );

    for (final child in node.nodes) {
      walk(child, next);
    }
    if (isBlock) flush();
  }

  for (final node in fragment.nodes) {
    walk(node, const InlineToken(''));
  }
  flush();
  return blocks;
}

/// HTML collapses runs of whitespace — including the newlines and tabs
/// of pretty-printed source — to a single space. Without this, a
/// nicely-indented chapter would render with the site author's
/// indentation baked into the prose.
String _collapseWhitespace(String raw) => raw.replaceAll(RegExp(r'\s+'), ' ');

/// Joins adjacent runs that share styling and trims the paragraph edges.
///
/// Merging matters for performance as much as correctness: nested spans
/// in scraped markup routinely produce dozens of identically-styled
/// fragments per paragraph, and every one of them is a separate
/// `TextSpan` for the engine to lay out.
List<InlineToken> _mergeAndTrim(List<InlineToken> tokens) {
  final merged = <InlineToken>[];
  for (final t in tokens) {
    if (merged.isNotEmpty && _sameStyle(merged.last, t)) {
      merged[merged.length - 1] = merged.last.copyWith(
        text: merged.last.text + t.text,
      );
    } else {
      merged.add(t);
    }
  }
  if (merged.isEmpty) return merged;
  merged[0] = merged.first.copyWith(text: merged.first.text.trimLeft());
  merged[merged.length - 1] = merged.last.copyWith(
    text: merged.last.text.trimRight(),
  );
  merged.removeWhere((t) => t.text.isEmpty);
  return merged;
}

bool _sameStyle(InlineToken a, InlineToken b) =>
    a.bold == b.bold &&
    a.italic == b.italic &&
    a.underline == b.underline &&
    a.strike == b.strike &&
    a.href == b.href;
