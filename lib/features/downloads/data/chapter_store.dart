// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Where downloaded chapters live, and how they're named.
//
// WHY AN ABSTRACTION
// ------------------
// Two storage backends, decided by platform:
//
//   * `LocalChapterStore`  — plain `dart:io` paths. Desktop (a folder the
//     user picks, default `~/Documents/Waraq`) and iOS (the app's own
//     Documents directory, which is exposed to the Files app).
//   * `SafChapterStore`    — Android. Direct file paths to shared storage
//     are dead on Android 11+, and `MANAGE_EXTERNAL_STORAGE` is both a
//     Play-policy rejection AND a bad fit for an app that runs untrusted
//     third-party JavaScript: it would turn a plugin escape into "read
//     every file on the phone". SAF scopes the grant to ONE folder the
//     user chose.
//
// Callers never branch on platform — they hold a `ChapterStore` and pass
// around an opaque `locator` (a filesystem path or a `content://` URI,
// depending on the backend) which is what `downloads.localPath` stores.
//
// WHY THE PATH IS DERIVED FROM THE CHAPTER, NOT LOOKED UP
// -------------------------------------------------------
// The old layout wrote `<chapterId>.txt` holding the raw plugin JSON
// envelope, inside app-private storage. That was wrong three ways: the
// user could not see the files, could not read them, and — because
// `chapterId` is a LOCAL AUTOINCREMENT id — the app could not recognise
// its own files after a reinstall. (LNReader has exactly this bug: it
// paths downloads by `<pluginId>/<novelId>/<chapterId>`, so a reinstall
// orphans every file; it papers over that by zipping the whole download
// folder into its backups.)
//
// Mihon gets it right, and this follows Mihon: the path is a pure
// function of the chapter, so "is this downloaded?" is answered by
// deriving the path and looking, and re-detection is just a walk of the
// tree. No index has to be consulted, kept in sync, or trusted.
//
// Where this improves on Mihon: Mihon keys purely on human-readable
// names, so a source renaming a series orphans its downloads. Each name
// here carries a trailing `[key]` — 8 hex of sha1 over the URL — so the
// readable part is free to change without breaking the match:
//
//   chapters/<sourceId>/<Novel title> [ab12cd34]/0001 - Ch 1 [ef567890].txt
//
// `index.json` is still written beside the chapters, but purely as a
// human-facing manifest. Nothing depends on it.

import 'dart:convert';

import 'package:crypto/crypto.dart';

/// Stable identity of a chapter — the same natural keys the backup format
/// uses, so a folder written on one device is recognisable on another.
class ChapterRef {
  const ChapterRef({
    required this.sourceId,
    required this.novelUrl,
    required this.novelTitle,
    required this.chapterUrl,
    required this.chapterName,
    required this.order,
  });

  final String sourceId;
  final String novelUrl;
  final String novelTitle;
  final String chapterUrl;
  final String chapterName;

  /// Reading order, used for the numeric filename prefix.
  final int order;
}

/// A chapter file found on disk that the app can re-attach to its DB.
///
/// Carries the DERIVED keys read straight off the path — not the original
/// URLs, which a folder tree can't give back. Matching happens by computing
/// the same keys from the library rows; see `DownloadService.rescanStorage`.
class DetectedChapter {
  const DetectedChapter({
    required this.sourceDir,
    required this.novelKey,
    required this.chapterKey,
    required this.locator,
    required this.novelDirLocator,
  });

  /// `sanitizeFileName(sourceId)` — the source folder's name.
  final String sourceDir;

  /// [shortKey] of the novel URL, from the novel folder's `[key]` suffix.
  final String novelKey;

  /// [shortKey] of the chapter URL, from the file's `[key]` suffix.
  final String chapterKey;

  /// Backend-specific handle stored in `downloads.localPath`.
  final String locator;

  /// Handle for the NOVEL FOLDER this file sits in, so the caller can
  /// ask for its `index.json` when the novel turns out to be unknown.
  final String novelDirLocator;
}

/// One file or folder in the store, named and addressable.
typedef StoredEntry = ({String name, String locator, bool isDir});

/// Backend-agnostic chapter storage.
abstract class ChapterStore {
  /// False when no location has been chosen yet (Android before the user
  /// picks a folder). Callers surface a "choose a folder" prompt instead
  /// of failing a download.
  bool get isReady;

  /// A short human description of where files go, for the settings row.
  String get displayLocation;

  /// Writes [text] for [ref] and returns the locator to persist.
  Future<String?> writeChapter(ChapterRef ref, String text);

  /// Reads a chapter back. Null when the file is gone.
  Future<String?> readChapter(String locator);

  /// Best-effort delete; a missing file is not an error.
  Future<void> deleteChapter(String locator);

  /// Walks the store and reports every chapter file it can identify.
  /// Powers "detect already-downloaded chapters".
  ///
  /// THROWS when the walk itself fails (no permission, revoked SAF
  /// grant, unreadable folder). It deliberately does NOT swallow those
  /// into an empty list: the caller uses the result to prune download
  /// rows whose file has vanished, and "I couldn't look" is
  /// indistinguishable from "there is nothing there" — which would
  /// erase a user's entire download index over a transient permission
  /// error. An empty list means the folder really is empty.
  Future<List<DetectedChapter>> scan();

  /// Writes an arbitrary file under the root. Backups use this so they
  /// land in the SAME user-chosen folder as the chapters — which is the
  /// whole reason an automatic backup is worth having: app-internal
  /// backups die with the app on uninstall.
  Future<String?> writeAuxFile(List<String> segments, List<int> bytes);

  /// Reads a file written by [writeAuxFile], or null when it is absent.
  ///
  /// Takes SEGMENTS rather than a locator because a locator is
  /// backend-shaped — a filesystem path locally, a document URI under SAF
  /// — and a caller that knows only "which image belongs to this chapter"
  /// has no way to produce one. Both backends already resolve a segment
  /// list from the root, so this asks them the question they can answer.
  Future<List<int>?> readAuxFile(List<String> segments);

  /// Locators of files directly inside `<root>/<dirName>`, sorted by name.
  Future<List<String>> listAux(String dirName);

  /// Best-effort delete of an aux file (backup rotation).
  Future<void> deleteAux(String locator);

  /// Deletes a file addressed the same way [writeAuxFile] wrote it.
  ///
  /// [deleteAux] needs a locator, which only the writer ever held. A
  /// caller that knows WHERE a file should be — the image cleanup on
  /// chapter delete — has segments and nothing else. Absent is success.
  Future<void> deleteAuxAt(List<String> segments);

  /// Entries directly inside `<root>/<dirName>`. Empty when absent.
  ///
  /// Generic listing, added so features that browse the user's folder
  /// (the local library) work identically on a filesystem path and on a
  /// SAF tree — the two cannot share `dart:io` code.
  Future<List<StoredEntry>> listRoot(String dirName);

  /// Entries directly inside [dirLocator].
  Future<List<StoredEntry>> listIn(String dirLocator);

  /// Reads a file as raw bytes. Null when absent or unreadable.
  ///
  /// Separate from [readChapter], which decodes UTF-8: running an image
  /// through a text decode corrupts it.
  Future<List<int>?> readBytes(String locator);

  /// Reads a novel folder's `index.json`, or null when absent/unreadable.
  ///
  /// Deliberately a SEPARATE call rather than something `scan()` returns:
  /// scanning is listing-only (on SAF every read is a binder round-trip),
  /// and the index is only needed for the rare folder whose novel isn't
  /// in the database. Paying for it per folder on every sweep would make
  /// the common case slow to serve the uncommon one.
  Future<String?> readNovelIndex(String novelDirLocator);

  /// Total bytes occupied by downloaded chapters.
  ///
  /// Measured rather than derived from a running total: the folder is
  /// the user's, and they can delete or add files in it at any time, so
  /// a counter we maintained would drift and then lie. Returns 0 rather
  /// than throwing when the store isn't ready or the walk fails — a
  /// storage figure is informational and must never break a screen.
  Future<int> usageBytes();
}

// ─── Naming ──────────────────────────────────────────────────────────

/// Short, stable key derived from a URL. Eight hex characters of sha1 —
/// 4 billion values, which is ample when the only collision domain is the
/// chapters of one novel.
String shortKey(String url) =>
    sha1.convert(utf8.encode(url)).toString().substring(0, 8);

/// Folder name for a novel: a readable title plus [shortKey] of its URL.
///
/// The key is what makes the path DERIVABLE — see the file header. Two
/// novels can share a title, and a source can rename a series between
/// downloads; the hash survives both, and the readable half keeps the
/// folder recognisable to a human browsing it.
String novelFolderName(String novelUrl, String novelTitle) =>
    '${sanitizeFileName(novelTitle)} [${shortKey(novelUrl)}]';

/// Folder holding a novel's chapter images, beside its chapters.
const String kChapterImagesDirName = 'images';

/// On-disk name for one chapter image.
///
/// Content-addressed by URL, which buys two things: an illustration that
/// recurs across chapters is stored once, and the reader can find the
/// file straight from the marker in the `.txt` without keeping an index
/// that could drift out of sync with the folder.
///
/// Deliberately NO extension. The type would have to come from the HTTP
/// response at write time — which a URL alone cannot tell you, and which
/// extensionless CDN URLs make unreliable — while the reader decodes from
/// the bytes regardless.
String chapterImageFileName(String imageUrl) =>
    sha1.convert(utf8.encode(imageUrl)).toString();

/// Where one chapter image lives, as segments from the storage root.
///
/// Mirrors `writeChapter`'s directory EXACTLY —
/// `<chapters>/<sourceId>/<novel>/` — and then an `images/` folder inside
/// it. An earlier version used only `novelFolderName`, which put the
/// files in a parallel top-level directory that had nothing to do with
/// the chapters; its test passed because the write and the read shared
/// the same wrong helper, so the code agreed with itself while
/// disagreeing with the store.
///
/// Every segment above the image name comes from the same functions
/// `writeChapter` uses, so the two cannot drift.
List<String> chapterImageSegments({
  required String sourceId,
  required String novelUrl,
  required String novelTitle,
  required String imageUrl,
}) => [
  kChaptersDirName,
  sanitizeFileName(sourceId),
  novelFolderName(novelUrl, novelTitle),
  kChapterImagesDirName,
  chapterImageFileName(imageUrl),
];

/// Per-novel record of which chapters claimed which image files.
///
/// Needed because [chapterImageFileName] is content-addressed: a
/// recurring illustration is stored ONCE and shared by every chapter that
/// uses it. That sharing is exactly why deleting a chapter cannot just
/// delete the images its text mentions — another downloaded chapter may
/// still be relying on them. This index records the owners, so a delete
/// can drop precisely the files nothing references any more.
///
/// Dot-prefixed so it sorts out of the way and reads as metadata to
/// someone browsing the folder by hand.
const String kChapterImageIndexFile = '.images.json';

/// Where that index lives — inside the novel's `images/` folder, beside
/// the files it describes, so moving or deleting the folder takes it too.
List<String> chapterImageIndexSegments({
  required String sourceId,
  required String novelUrl,
  required String novelTitle,
}) => [
  kChaptersDirName,
  sanitizeFileName(sourceId),
  novelFolderName(novelUrl, novelTitle),
  kChapterImagesDirName,
  kChapterImageIndexFile,
];

/// Identifies the chapter that claimed an image. The chapter URL is the
/// only handle available at BOTH write time (the downloader has it) and
/// delete time (the chapter row has it), which a file locator is not.
String chapterImageOwnerKey(String chapterUrl) => shortKey(chapterUrl);

/// `{imageFileName: {ownerKey, ...}}`.
///
/// Tolerant by construction: anything unparseable yields an EMPTY index
/// rather than throwing. A damaged index then means "no ownership known",
/// which the caller treats as "keep the file" — wasting disk is a far
/// better failure than deleting images a chapter still needs.
Map<String, Set<String>> decodeChapterImageIndex(String raw) {
  try {
    final decoded = jsonDecode(raw);
    if (decoded is! Map) return {};
    final out = <String, Set<String>>{};
    for (final entry in decoded.entries) {
      final key = entry.key;
      final value = entry.value;
      if (key is! String || value is! List) continue;
      out[key] = {
        for (final owner in value)
          if (owner is String) owner,
      };
    }
    return out;
  } catch (_) {
    return {};
  }
}

String encodeChapterImageIndex(Map<String, Set<String>> index) => jsonEncode({
  for (final entry in index.entries)
    if (entry.value.isNotEmpty) entry.key: entry.value.toList()..sort(),
});

/// `0001 - Chapter name [a1b2c3d4].txt`
///
/// The numeric prefix gives reading order in any file browser; the trailing
/// key identifies the chapter independently of its title.
String chapterFileName(int order, String chapterName, String chapterUrl) {
  final n = order.toString().padLeft(4, '0');
  return '$n - ${sanitizeFileName(chapterName)} [${shortKey(chapterUrl)}].txt';
}

/// Extracts the `[key]` from a novel folder or chapter file name.
/// Null when the name doesn't carry one (a file the user renamed, or one
/// written before this scheme).
///
/// Tolerates a trailing ` (N)` because Android's SAF appends exactly
/// that when asked to create a document whose name already exists. We
/// now always write with `overwrite: true`, but folders written before
/// that fix contain `... [key] (1).txt` duplicates, and they have to be
/// VISIBLE to a scan before they can be cleaned up — an unmatched name
/// is an orphan nothing can find or delete.
String? keyFromName(String name) {
  final match = RegExp(
    r'\[([0-9a-f]{8})\](?:\s*\(\d+\))?(?:\.txt)?(?:\s*\(\d+\))?$',
  ).firstMatch(name.trim());
  return match?.group(1);
}

/// Recovers a readable chapter name from a file name we wrote:
/// `0001 - Chapter One [ab12cd34].txt` -> `Chapter One`.
///
/// Used when rebuilding chapter rows from a folder alone, where the file
/// name is the only record of what the chapter was called. Falls back to
/// the whole name rather than an empty string — a chapter listed as ""
/// is worse than one listed by its file name.
String chapterNameFromFileName(String fileName) {
  var n = fileName;
  if (n.toLowerCase().endsWith('.txt')) n = n.substring(0, n.length - 4);
  // Leading reading-order prefix, then the trailing identity key.
  n = n.replaceFirst(RegExp(r'^\d+\s*-\s*'), '');
  n = n.replaceFirst(RegExp(r'\s*\[[0-9a-f]{8}\]\s*(\(\d+\))?\s*$'), '');
  return n.trim().isEmpty ? fileName : n.trim();
}

/// True when [name] is a SAF-generated duplicate rather than a name we
/// chose — `index (1).json`, `0001 - Ch [key] (2).txt`.
///
/// Used to clean up after the missing-`overwrite` bug. Deliberately
/// narrow: it matches only the shape Android itself produces, so a file
/// the user put in the folder is never a candidate for deletion.
bool isSafDuplicateName(String name) =>
    RegExp(r'\s\(\d+\)(\.[A-Za-z0-9]+)?$').hasMatch(name.trim());

/// Thrown by [ChapterStore.scan] when the folder cannot be READ, as
/// opposed to being readable and empty.
///
/// The distinction is the whole point: the reindex prunes download rows
/// whose files it did not find, so an unreadable folder reported as
/// "empty" erases the user's entire download index. Callers must let
/// this propagate rather than folding it into a result.
class ChapterStoreUnavailable implements Exception {
  const ChapterStoreUnavailable(this.message);

  final String message;

  @override
  String toString() => 'ChapterStoreUnavailable: $message';
}

/// Name of the per-novel manifest.
///
/// **Not authoritative.** It exists so a human poking around the folder can
/// see which file is which chapter. Detection reads the keys embedded in
/// the names instead, so deleting or corrupting this file costs nothing —
/// which is the whole reason it stopped being the source of truth.
const String kChapterIndexFile = 'index.json';

/// Top-level folder inside the chosen location.
const String kChaptersDirName = 'chapters';

/// Builds the `index.json` payload for a novel folder.
String encodeChapterIndex({
  required String sourceId,
  required String novelUrl,
  required String novelTitle,
  required Map<String, String> filesToChapterUrl,
}) {
  return const JsonEncoder.withIndent('  ').convert({
    'sourceId': sourceId,
    'novelUrl': novelUrl,
    'novelTitle': novelTitle,
    'chapters': filesToChapterUrl,
  });
}

/// Parsed `index.json`, or null when it's missing/corrupt.
ChapterIndex? decodeChapterIndex(String raw) {
  try {
    final json = jsonDecode(raw);
    if (json is! Map<String, dynamic>) return null;
    final sourceId = json['sourceId'] as String?;
    final novelUrl = json['novelUrl'] as String?;
    if (sourceId == null || novelUrl == null) return null;
    final chapters = <String, String>{};
    final raw2 = json['chapters'];
    if (raw2 is Map) {
      raw2.forEach((k, v) {
        if (k is String && v is String) chapters[k] = v;
      });
    }
    return ChapterIndex(
      sourceId: sourceId,
      novelUrl: novelUrl,
      novelTitle: (json['novelTitle'] as String?) ?? '',
      chapters: chapters,
    );
  } catch (_) {
    return null;
  }
}

class ChapterIndex {
  const ChapterIndex({
    required this.sourceId,
    required this.novelUrl,
    required this.novelTitle,
    required this.chapters,
  });

  final String sourceId;
  final String novelUrl;
  final String novelTitle;

  /// filename → chapter URL
  final Map<String, String> chapters;
}

/// Makes [raw] safe as a file/folder name on every platform we ship to.
///
/// Windows is the strict one: it rejects `\ / : * ? " < > |`, forbids a
/// handful of reserved device names, and silently eats a trailing dot or
/// space (which would let two chapters collide on one name). Names are
/// capped so a long Arabic title can't blow past the path limit.
String sanitizeFileName(String raw) {
  var name = raw
      .replaceAll(RegExp(r'[\\/:*?"<>|]'), ' ')
      .replaceAll(RegExp(r'[\x00-\x1F\x7F]'), '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  const reserved = {
    'CON',
    'PRN',
    'AUX',
    'NUL',
    'COM1',
    'COM2',
    'COM3',
    'COM4',
    'COM5',
    'COM6',
    'COM7',
    'COM8',
    'COM9',
    'LPT1',
    'LPT2',
    'LPT3',
    'LPT4',
    'LPT5',
    'LPT6',
    'LPT7',
    'LPT8',
    'LPT9',
  };
  if (reserved.contains(name.toUpperCase())) name = '_$name';
  name = _truncateForFileName(name);
  name = name.replaceAll(RegExp(r'[. ]+$'), '');
  return name.isEmpty ? 'untitled' : name;
}

/// Longest a sanitized name may be, in UTF-8 BYTES.
///
/// Filesystems cap on bytes, not characters: ext4 and most Android
/// volumes stop at 255 per component, and the full name also carries a
/// `0001 - ` prefix, a ` [key]` suffix and `.txt`. 180 leaves room for
/// all of that with margin.
const int _kMaxNameBytes = 180;

/// Longest in CHARACTERS, so a name stays readable in a file browser
/// even when every character is a single byte.
const int _kMaxNameChars = 80;

/// Truncates on a RUNE boundary, under both a character and a byte cap.
///
/// `substring` counts UTF-16 code units, so cutting at a fixed index can
/// land in the middle of a surrogate pair and leave an unpaired
/// surrogate in the name. That is not a cosmetic problem: the string
/// then crosses a platform channel to SAF, or reaches `Directory.create`
/// on Windows, and the write fails — so a novel whose title happens to
/// carry an emoji past the cut point simply cannot be downloaded, with
/// an error that points nowhere near the title.
///
/// Bytes matter separately: 80 emoji are 320 UTF-8 bytes and would blow
/// past a 255-byte component limit while being only 80 "characters".
String _truncateForFileName(String name) {
  if (name.length <= _kMaxNameChars &&
      utf8.encode(name).length <= _kMaxNameBytes) {
    return name;
  }
  final buffer = StringBuffer();
  var chars = 0;
  var bytes = 0;
  for (final rune in name.runes) {
    final piece = String.fromCharCode(rune);
    final pieceBytes = utf8.encode(piece).length;
    if (chars + 1 > _kMaxNameChars || bytes + pieceBytes > _kMaxNameBytes) {
      break;
    }
    buffer.write(piece);
    chars++;
    bytes += pieceBytes;
  }
  return buffer.toString().trim();
}
