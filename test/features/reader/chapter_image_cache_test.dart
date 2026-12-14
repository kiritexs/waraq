// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// The reader's saved-image cache must stay bounded and must not remember
// "no saved copy" past the chapter it was looked up for.

import 'dart:typed_data';

import 'package:flutter/painting.dart' show MemoryImage;
import 'package:flutter_test/flutter_test.dart';

import 'package:novel/features/reader/ui/chapter_image_cache.dart';

MemoryImage _image(int bytes) => MemoryImage(Uint8List(bytes));

void main() {
  test('keeps at most maxEntries pictures, dropping the oldest', () {
    final cache = ChapterImageCache(maxEntries: 3);
    for (var i = 0; i < 5; i++) {
      cache.putHit('img$i', _image(10));
    }

    expect(cache.length, 3);
    expect(cache['img0'], isNull);
    expect(cache['img1'], isNull);
    expect(cache['img4'], isNotNull);
  });

  test('keeps at most maxBytes of picture data', () {
    final cache = ChapterImageCache(maxBytes: 100);
    cache
      ..putHit('a', _image(40))
      ..putHit('b', _image(40))
      ..putHit('c', _image(40));

    expect(cache.bytes, lessThanOrEqualTo(100));
    expect(cache['a'], isNull, reason: 'the oldest goes first');
    expect(cache['c'], isNotNull);
  });

  test('a picture looked at again is the last to go', () {
    final cache = ChapterImageCache(maxEntries: 2)
      ..putHit('a', _image(1))
      ..putHit('b', _image(1));
    expect(cache['a'], isNotNull); // scrolled back over `a`

    cache.putHit('c', _image(1));

    expect(cache['a'], isNotNull);
    expect(cache['b'], isNull);
  });

  test('one picture bigger than the whole budget is not kept', () {
    final cache = ChapterImageCache(maxBytes: 100)..putHit('small', _image(10));

    cache.putHit('huge', _image(500));

    expect(cache['huge'], isNull);
    expect(cache['small'], isNotNull, reason: 'it must not evict the rest');
  });

  test('"no saved copy" is forgotten when the next chapter opens', () {
    // Read online, then downloaded: the next open must look again rather
    // than draw from the network for the rest of the session.
    final cache = ChapterImageCache()..putMiss('img');
    expect(cache.contains('img'), isTrue);

    cache.clearMisses();

    expect(cache.contains('img'), isFalse);
  });

  test('a saved copy found later replaces the miss', () {
    final cache = ChapterImageCache()..putMiss('img');

    cache.putHit('img', _image(10));
    cache.clearMisses();

    expect(cache['img'], isNotNull);
  });
}
