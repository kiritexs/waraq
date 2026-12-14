// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Saved chapter images already resolved, so scrolling back over a picture
// neither re-reads it from storage nor re-decodes it.
//
// Two problems this solves, both reported as the reader "reloading images
// and lagging":
//
//   * `ListView.builder` destroys an off-screen item's State and builds a
//     fresh one when it scrolls back, so every pass over the same picture
//     re-read it from disk — and on Android that is a content-provider
//     round trip, mid-scroll.
//   * `Image.memory(Uint8List.fromList(bytes))` mints a NEW provider
//     identity on every build, which misses Flutter's image cache and
//     re-DECODES the picture each time. Holding one `MemoryImage` instance
//     per image keeps that identity stable, so it decodes once.
//
// What it must NOT do, and used to: grow without limit, holding the raw
// bytes of every picture seen in the session, and remember "no saved copy"
// forever — so a chapter read online and downloaded later kept drawing
// from the network, because the miss from the first read was never
// re-checked.

import 'package:flutter/painting.dart' show MemoryImage;

class ChapterImageCache {
  ChapterImageCache({this.maxEntries = 48, this.maxBytes = 32 * 1024 * 1024});

  /// Saved pictures kept, by count and by their encoded size. The decoded
  /// bitmaps live in Flutter's own (bounded) image cache; this holds the
  /// file bytes those are decoded from.
  final int maxEntries;
  final int maxBytes;

  /// Oldest first; a lookup moves an entry to the end.
  final Map<String, MemoryImage> _hits = {};
  int _bytes = 0;

  /// Images known to have no saved copy. Kept only for the chapter being
  /// read — enough to stop the store being asked again on every scroll —
  /// and dropped by [clearMisses] when a chapter opens, so a copy saved
  /// since is found next time.
  final Set<String> _misses = {};

  /// Whether [key] has been looked up: found, or known to be absent.
  bool contains(String key) => _hits.containsKey(key) || _misses.contains(key);

  /// The saved image for [key]; null when there is none or it is not
  /// known yet. Marks it as recently used.
  MemoryImage? operator [](String key) {
    final hit = _hits.remove(key);
    if (hit != null) _hits[key] = hit;
    return hit;
  }

  void putHit(String key, MemoryImage image) {
    _misses.remove(key);
    final old = _hits.remove(key);
    if (old != null) _bytes -= old.bytes.lengthInBytes;
    final size = image.bytes.lengthInBytes;
    // A single picture bigger than the whole budget is drawn but not kept:
    // keeping it would evict everything else for one image.
    if (size > maxBytes) return;
    _hits[key] = image;
    _bytes += size;
    while (_hits.length > maxEntries || _bytes > maxBytes) {
      final oldest = _hits.keys.first;
      _bytes -= _hits.remove(oldest)!.bytes.lengthInBytes;
    }
  }

  void putMiss(String key) => _misses.add(key);

  void clearMisses() => _misses.clear();

  void clear() {
    _hits.clear();
    _misses.clear();
    _bytes = 0;
  }

  int get length => _hits.length;
  int get bytes => _bytes;
}

/// The reader's one cache.
final ChapterImageCache chapterImageCache = ChapterImageCache();
