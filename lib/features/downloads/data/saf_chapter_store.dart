// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Android chapter store, backed by the Storage Access Framework.
//
// The user picks ONE folder (once). Android hands back a `content://` tree
// URI plus a persistable permission that survives reboots, and everything
// the app writes lives inside that folder — visible in any file manager,
// surviving uninstall, and re-attachable on a fresh install because each
// folder and file name carries a `[key]` derived from its URL.
//
// Why not the simpler options:
//   * `/Android/data/<pkg>/` — plain paths, but Android 11+ hides it from
//     file managers entirely, and it is wiped on uninstall.
//   * `MANAGE_EXTERNAL_STORAGE` — plain paths and trivial to implement,
//     but Play-policy restricts it to file managers, AND this app executes
//     untrusted third-party JavaScript: a plugin escape would then reach
//     every file on the device. Scoping the grant to one folder is the
//     correct posture here, not just the compliant one.
//   * `MediaStore` — no permission needed and visible, but ownership is
//     per-install: after a reinstall the app can no longer read the files
//     it wrote, which defeats re-detection.
//
// The locator stored in `downloads.localPath` is a `content://` document
// URI. Everything goes through `saf_stream` — `dart:io` cannot touch these.

import 'dart:convert';
import 'dart:typed_data';

import 'package:saf_stream/saf_stream.dart';
import 'package:saf_util/saf_util.dart';

import '../../../core/utils/logger.dart';
import 'chapter_store.dart';

class SafChapterStore implements ChapterStore {
  SafChapterStore({required this.treeUri, SafUtil? util, SafStream? stream})
    : _util = util ?? SafUtil(),
      _stream = stream ?? SafStream();

  /// The persisted tree URI of the folder the user picked, or null when
  /// they haven't chosen one yet.
  final String? treeUri;

  final SafUtil _util;
  final SafStream _stream;

  @override
  bool get isReady => treeUri != null && treeUri!.isNotEmpty;

  @override
  String get displayLocation => _prettyUri(treeUri);

  @override
  Future<String?> writeChapter(ChapterRef ref, String text) async {
    final root = treeUri;
    if (root == null) return null;
    try {
      final dir = await _util.mkdirp(root, [
        kChaptersDirName,
        sanitizeFileName(ref.sourceId),
        novelFolderName(ref.novelUrl, ref.novelTitle),
      ]);
      final fileName = chapterFileName(
        ref.order,
        ref.chapterName,
        ref.chapterUrl,
      );
      // Written to `.part` first, then renamed into place.
      //
      // Not decoration: this used to write straight to the final name, so
      // being killed mid-write (which Android does freely to a
      // backgrounded app) left a TRUNCATED chapter under the correct name
      // carrying the correct `[key]`. `reindexStorage` then adopted it as
      // a completed download on the next resume — a chapter that reads as
      // downloaded but stops halfway, and that the queue refuses to fetch
      // again because it is already `done`. A `.part` file has no `[key]`
      // suffix, so `scan()` ignores it and a crash leaves harmless litter
      // instead. The local store has always done temp-then-rename; this
      // brings SAF in line.
      final partName = '$fileName.part';
      final written = await _stream.writeFileBytes(
        dir.uri,
        partName,
        'text/plain',
        Uint8List.fromList(utf8.encode(text)),
        // MUST be true. Without it SAF does NOT replace a same-named
        // document — it invents `... (1).txt` and leaves the original
        // behind. Re-downloading a chapter therefore accumulated a new
        // copy every time, and because the generated suffix falls
        // outside the `[key]` naming, the old file became invisible to
        // `scan()` and un-deletable through `remove()`.
        overwrite: true,
      );
      // `rename` will NOT overwrite either — it invents the same `(1)`
      // suffix — so the previous copy has to go first.
      final previous = await _util.child(dir.uri, [fileName]);
      if (previous != null && !previous.isDir) {
        await _util.delete(previous.uri, false);
      }
      final renamed = await _util.rename(
        written.uri.toString(),
        false,
        fileName,
      );
      await _updateIndex(dir.uri, ref, fileName);
      return renamed.uri.toString();
    } catch (e) {
      log.w('[chapters/saf] write failed for ${ref.chapterUrl}: $e');
      return null;
    }
  }

  Future<void> _updateIndex(
    String dirUri,
    ChapterRef ref,
    String fileName,
  ) async {
    try {
      final entries = <String, String>{};
      final existingFile = await _util.child(dirUri, [kChapterIndexFile]);
      if (existingFile != null) {
        final bytes = await _stream.readFileBytes(existingFile.uri);
        final parsed = decodeChapterIndex(utf8.decode(bytes));
        if (parsed != null) entries.addAll(parsed.chapters);
      }
      entries[fileName] = ref.chapterUrl;
      // Same trap as the chapter write above: default SAF behaviour is
      // to generate `index (1).json` rather than replace, which is
      // exactly what produced multiple index files per novel folder.
      await _stream.writeFileBytes(
        dirUri,
        kChapterIndexFile,
        'application/json',
        Uint8List.fromList(
          utf8.encode(
            encodeChapterIndex(
              sourceId: ref.sourceId,
              novelUrl: ref.novelUrl,
              novelTitle: ref.novelTitle,
              filesToChapterUrl: entries,
            ),
          ),
        ),
        overwrite: true,
      );
    } catch (e) {
      // A missing index only costs re-detection, never the chapter itself.
      log.w('[chapters/saf] index update failed: $e');
    }
  }

  @override
  Future<String?> readChapter(String locator) async {
    try {
      final bytes = await _stream.readFileBytes(locator);
      return utf8.decode(bytes);
    } catch (e) {
      log.w('[chapters/saf] read failed for $locator: $e');
      return null;
    }
  }

  @override
  Future<void> deleteChapter(String locator) async {
    try {
      await _util.delete(locator, false);
    } catch (e) {
      log.w('[chapters/saf] delete failed for $locator: $e');
    }
  }

  /// Walks the tree and reports every `.txt` whose name carries a key.
  ///
  /// Listing only — no document is opened. That matters more here than on
  /// a local disk: every SAF read is a binder round-trip, so reading an
  /// index per novel would make a rescan of a large library crawl.
  @override
  Future<List<DetectedChapter>> scan() async {
    final root = treeUri;
    final found = <DetectedChapter>[];
    if (root == null) return found;
    try {
      // Same distinction as the local store. A tree we cannot reach —
      // grant revoked, folder deleted, or a path restored from another
      // device that is not a SAF URI at all — must THROW, because the
      // reindex treats an empty scan as "every download is gone".
      if (!await _util.exists(root, true)) {
        throw ChapterStoreUnavailable(
          'The download folder is no longer accessible.',
        );
      }
      final chaptersDir = await _util.child(root, [kChaptersDirName]);
      // Reachable root, no `chapters/` yet: genuinely nothing
      // downloaded.
      if (chaptersDir == null) return found;
      for (final sourceDir in await _util.list(chaptersDir.uri)) {
        if (!sourceDir.isDir) continue;
        for (final novelDir in await _util.list(sourceDir.uri)) {
          if (!novelDir.isDir) continue;
          final novelKey = keyFromName(novelDir.name);
          if (novelKey == null) continue;
          for (final doc in await _util.list(novelDir.uri)) {
            if (doc.isDir || !doc.name.endsWith('.txt')) continue;
            final chapterKey = keyFromName(doc.name);
            if (chapterKey == null) continue;
            found.add(
              DetectedChapter(
                sourceDir: sourceDir.name,
                novelKey: novelKey,
                chapterKey: chapterKey,
                locator: doc.uri,
                novelDirLocator: novelDir.uri,
              ),
            );
          }
        }
      }
    } catch (e) {
      // Rethrow — see the interface docs. A revoked SAF grant surfaces
      // here, and reporting it as "the folder is empty" would wipe the
      // user's download index.
      log.w('[chapters/saf] scan failed: $e');
      rethrow;
    }
    return found;
  }

  /// Writes an arbitrary file under the tree (backups live beside the
  /// chapters, in the same folder the user picked).
  @override
  Future<String?> writeAuxFile(List<String> segments, List<int> bytes) async {
    final root = treeUri;
    if (root == null) return null;
    try {
      final dir = await _util.mkdirp(
        root,
        segments.take(segments.length - 1).toList(),
      );
      final written = await _stream.writeFileBytes(
        dir.uri,
        segments.last,
        'application/octet-stream',
        Uint8List.fromList(bytes),
        // Backup names carry a timestamp so collisions are rare, but a
        // rotation that re-used a name would otherwise silently pile up
        // copies instead of replacing.
        overwrite: true,
      );
      return written.uri.toString();
    } catch (e) {
      log.w('[chapters/saf] aux write failed: $e');
      return null;
    }
  }

  @override
  Future<List<int>?> readBytes(String locator) async {
    try {
      return await _stream.readFileBytes(locator);
    } catch (e) {
      log.w('[chapters/saf] byte read failed for $locator: $e');
      return null;
    }
  }

  @override
  Future<List<StoredEntry>> listRoot(String dirName) async {
    final root = treeUri;
    if (root == null) return const [];
    try {
      final dir = await _util.child(root, [dirName]);
      if (dir == null) return const [];
      // Awaited here, so a failure lands in the catch below.
      return await listIn(dir.uri);
    } catch (e) {
      log.w('[chapters/saf] listRoot failed: $e');
      return const [];
    }
  }

  @override
  Future<List<StoredEntry>> listIn(String dirLocator) async {
    try {
      return [
        for (final d in await _util.list(dirLocator))
          (name: d.name, locator: d.uri, isDir: d.isDir),
      ];
    } catch (e) {
      log.w('[chapters/saf] list failed: $e');
      return const [];
    }
  }

  @override
  Future<String?> readNovelIndex(String novelDirLocator) async {
    try {
      final doc = await _util.child(novelDirLocator, [kChapterIndexFile]);
      if (doc == null) return null;
      return utf8.decode(await _stream.readFileBytes(doc.uri));
    } catch (e) {
      log.w('[chapters/saf] index read failed: $e');
      return null;
    }
  }

  @override
  Future<int> usageBytes() async {
    final root = treeUri;
    if (root == null) return 0;
    try {
      final chaptersDir = await _util.child(root, [kChaptersDirName]);
      if (chaptersDir == null) return 0;
      var total = 0;
      // Three levels deep and no deeper — the layout is
      // chapters/<source>/<novel>/<file>, so a generic recursive walk
      // would cost extra binder round-trips to discover nothing.
      for (final sourceDir in await _util.list(chaptersDir.uri)) {
        if (!sourceDir.isDir) continue;
        for (final novelDir in await _util.list(sourceDir.uri)) {
          if (!novelDir.isDir) continue;
          for (final doc in await _util.list(novelDir.uri)) {
            if (doc.isDir) continue;
            // `length` is -1 when the provider doesn't report a size.
            if (doc.length > 0) total += doc.length;
          }
        }
      }
      return total;
    } catch (e) {
      log.w('[chapters/saf] usage scan failed: $e');
      return 0;
    }
  }

  @override
  Future<void> deleteAux(String locator) async {
    try {
      await _util.delete(locator, false);
    } catch (e) {
      log.w('[chapters/saf] aux delete failed: $e');
    }
  }

  @override
  Future<void> deleteAuxAt(List<String> segments) async {
    final root = treeUri;
    if (root == null) return;
    try {
      // `child` walks the whole segment list in one call, and returns
      // null when any level is missing — which is already success here.
      final doc = await _util.child(root, segments);
      if (doc == null || doc.isDir) return;
      await _util.delete(doc.uri, false);
    } catch (e) {
      log.w('[chapters/saf] aux delete failed for ${segments.join("/")}: $e');
    }
  }

  @override
  Future<List<int>?> readAuxFile(List<String> segments) async {
    final root = treeUri;
    if (root == null) return null;
    try {
      // `child` resolves a whole segment list from the root, so a nested
      // `<novel>/images/<name>` needs no per-level walk.
      final doc = await _util.child(root, segments);
      if (doc == null || doc.isDir) return null;
      return await _stream.readFileBytes(doc.uri);
    } catch (e) {
      log.w('[chapters/saf] aux read failed for ${segments.join("/")}: $e');
      return null;
    }
  }

  Future<List<String>> listAux(String dirName) async {
    final root = treeUri;
    if (root == null) return const [];
    try {
      final dir = await _util.child(root, [dirName]);
      if (dir == null) return const [];
      final files = await _util.list(dir.uri);
      final names = files.where((f) => !f.isDir).toList()
        ..sort((a, b) => a.name.compareTo(b.name));
      return [for (final f in names) f.uri];
    } catch (_) {
      return const [];
    }
  }
}

/// SAF tree URIs are unreadable (`content://com.android.externalstorage.
/// documents/tree/primary%3AWaraq`). Show the decoded tail so the settings
/// row reads like a folder name.
String _prettyUri(String? uri) {
  if (uri == null || uri.isEmpty) return '';
  try {
    final decoded = Uri.decodeFull(uri);
    final marker = decoded.lastIndexOf(':');
    final tail = marker >= 0 ? decoded.substring(marker + 1) : decoded;
    return tail.isEmpty ? decoded : tail;
  } catch (_) {
    return uri;
  }
}
