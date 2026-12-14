// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// `dart:io` chapter store — desktop and iOS.
//
// Neither platform has Android's scoped-storage problem:
//   * Desktop: the user picks any folder (default `~/Documents/Waraq`) and
//     we write to it directly.
//   * iOS: there is no user-visible filesystem to pick from, so chapters
//     live in the app's own Documents directory — which IS exposed to the
//     Files app once `UIFileSharingEnabled` +
//     `LSSupportsOpeningDocumentsInPlace` are set, so the user can still
//     browse, read and copy them out.
//
// The locator stored in `downloads.localPath` is an absolute file path.

import 'dart:io';

import 'package:path/path.dart' as p;

import '../../../core/utils/logger.dart';
import 'chapter_store.dart';

class LocalChapterStore implements ChapterStore {
  LocalChapterStore(this.root);

  /// Base directory. Chapters live under `<root>/chapters/...`.
  final Directory root;

  @override
  bool get isReady => true;

  @override
  String get displayLocation => root.path;

  Directory get _chaptersDir => Directory(p.join(root.path, kChaptersDirName));

  @override
  Future<String?> writeChapter(ChapterRef ref, String text) async {
    try {
      final dir = Directory(
        p.join(
          _chaptersDir.path,
          sanitizeFileName(ref.sourceId),
          novelFolderName(ref.novelUrl, ref.novelTitle),
        ),
      );
      if (!await dir.exists()) await dir.create(recursive: true);

      final fileName = chapterFileName(
        ref.order,
        ref.chapterName,
        ref.chapterUrl,
      );
      final file = File(p.join(dir.path, fileName));
      // Atomic-ish: write a temp then rename, so a crash mid-write can't
      // leave a truncated chapter that later reads as the whole thing.
      final tmp = File('${file.path}.tmp');
      await tmp.writeAsString(text, flush: true);
      if (await file.exists()) await file.delete();
      await tmp.rename(file.path);

      await _updateIndex(dir, ref, fileName);
      return file.path;
    } catch (e) {
      log.w('[chapters] write failed for ${ref.chapterUrl}: $e');
      return null;
    }
  }

  /// Rewrites the novel folder's `index.json` with this chapter added.
  ///
  /// Best-effort and non-load-bearing — detection reads the `[key]` in each
  /// filename, so a failure here costs nothing but the human-readable
  /// manifest. That is why it never propagates an error.
  Future<void> _updateIndex(
    Directory dir,
    ChapterRef ref,
    String fileName,
  ) async {
    try {
      final indexFile = File(p.join(dir.path, kChapterIndexFile));
      final entries = <String, String>{};
      if (await indexFile.exists()) {
        final existing = decodeChapterIndex(await indexFile.readAsString());
        if (existing != null) entries.addAll(existing.chapters);
      }
      entries[fileName] = ref.chapterUrl;
      await indexFile.writeAsString(
        encodeChapterIndex(
          sourceId: ref.sourceId,
          novelUrl: ref.novelUrl,
          novelTitle: ref.novelTitle,
          filesToChapterUrl: entries,
        ),
        flush: true,
      );
    } catch (e) {
      log.w('[chapters] manifest update failed (harmless): $e');
    }
  }

  @override
  Future<String?> readChapter(String locator) async {
    try {
      final file = File(locator);
      if (!await file.exists()) return null;
      return await file.readAsString();
    } catch (e) {
      log.w('[chapters] read failed for $locator: $e');
      return null;
    }
  }

  @override
  Future<void> deleteChapter(String locator) async {
    try {
      final file = File(locator);
      if (await file.exists()) await file.delete();
      // Keep the manifest tidy as well. Not required for correctness —
      // a scan reports only files that exist — but a stale entry would
      // mislead anyone reading the folder by hand.
      final dir = file.parent;
      final indexFile = File(p.join(dir.path, kChapterIndexFile));
      if (await indexFile.exists()) {
        final existing = decodeChapterIndex(await indexFile.readAsString());
        if (existing != null) {
          final entries = Map<String, String>.from(existing.chapters)
            ..remove(p.basename(locator));
          await indexFile.writeAsString(
            encodeChapterIndex(
              sourceId: existing.sourceId,
              novelUrl: existing.novelUrl,
              novelTitle: existing.novelTitle,
              filesToChapterUrl: entries,
            ),
            flush: true,
          );
        }
      }
    } catch (e) {
      log.w('[chapters] delete failed for $locator: $e');
    }
  }

  /// Walks `chapters/<source>/<novel>/*.txt` and reports every file whose
  /// name carries a key. Nothing is read or parsed — the tree itself is the
  /// index, so this stays cheap even on a large library.
  @override
  Future<List<DetectedChapter>> scan() async {
    final found = <DetectedChapter>[];
    try {
      // "I could not look" and "there is nothing there" must stay
      // DISTINGUISHABLE — the reindex prunes on the second and aborts on
      // the first, so conflating them deletes the user's whole download
      // index.
      //
      // A missing ROOT means the configured folder is gone or was never
      // valid here: restoring a backup made on Android used to write an
      // Android `content://` tree URI into this device's `storage_root`,
      // and this store would then report an empty, perfectly readable
      // folder. `isReady` cannot catch it — for a local directory it is
      // unconditionally true.
      //
      // `exists()` itself can THROW rather than answer — a restored
      // `content://` URI is not valid path syntax on Windows, which
      // raises PathNotFoundException. Both outcomes mean the same thing
      // to a caller, so both become the same exception: nobody
      // downstream should have to know which platform said no, or how.
      var rootExists = false;
      try {
        rootExists = await root.exists();
      } catch (e) {
        throw ChapterStoreUnavailable('Cannot read ${root.path}: $e');
      }
      if (!rootExists) {
        throw ChapterStoreUnavailable(
          'The download folder does not exist: ${root.path}',
        );
      }
      // A missing `chapters/` INSIDE a real root is the honest empty
      // case — nothing has been downloaded yet.
      if (!await _chaptersDir.exists()) return found;
      await for (final sourceDir in _chaptersDir.list()) {
        if (sourceDir is! Directory) continue;
        await for (final novelDir in sourceDir.list()) {
          if (novelDir is! Directory) continue;
          final novelKey = keyFromName(p.basename(novelDir.path));
          if (novelKey == null) continue;
          await for (final file in novelDir.list()) {
            if (file is! File) continue;
            final name = p.basename(file.path);
            if (!name.endsWith('.txt')) continue;
            final chapterKey = keyFromName(name);
            if (chapterKey == null) continue;
            found.add(
              DetectedChapter(
                sourceDir: p.basename(sourceDir.path),
                novelKey: novelKey,
                chapterKey: chapterKey,
                locator: file.path,
                novelDirLocator: novelDir.path,
              ),
            );
          }
        }
      }
    } catch (e) {
      // Rethrow — see the interface docs. Reporting a failed walk as an
      // empty folder would let the caller prune every download row.
      log.w('[chapters] scan failed: $e');
      rethrow;
    }
    return found;
  }

  /// Writes an arbitrary file under the root (used for backups so they
  /// land beside the chapters, in the same user-visible folder).
  @override
  Future<String?> writeAuxFile(List<String> segments, List<int> bytes) async {
    try {
      final dir = Directory(
        p.joinAll([root.path, ...segments.take(segments.length - 1)]),
      );
      if (!await dir.exists()) await dir.create(recursive: true);
      final file = File(p.join(dir.path, segments.last));
      final tmp = File('${file.path}.tmp');
      await tmp.writeAsBytes(bytes, flush: true);
      if (await file.exists()) await file.delete();
      await tmp.rename(file.path);
      return file.path;
    } catch (e) {
      log.w('[chapters] aux write failed: $e');
      return null;
    }
  }

  /// Bytes of every file directly inside `<root>/<dir>`, newest name last.
  @override
  @override
  Future<List<int>?> readAuxFile(List<String> segments) async {
    try {
      final file = File(p.joinAll([root.path, ...segments]));
      if (!await file.exists()) return null;
      return await file.readAsBytes();
    } catch (e) {
      // Absent or unreadable are the same answer to the caller: there is
      // no local copy, use the network. This must not throw on the
      // reading path.
      log.w('[chapters/local] aux read failed for ${segments.join("/")}: $e');
      return null;
    }
  }

  Future<List<String>> listAux(String dirName) async {
    try {
      final dir = Directory(p.join(root.path, dirName));
      if (!await dir.exists()) return const [];
      final names = <String>[];
      await for (final e in dir.list()) {
        if (e is File) names.add(e.path);
      }
      names.sort();
      return names;
    } catch (_) {
      return const [];
    }
  }

  @override
  Future<List<int>?> readBytes(String locator) async {
    try {
      final f = File(locator);
      return await f.exists() ? await f.readAsBytes() : null;
    } catch (e) {
      log.w('[chapters] byte read failed for $locator: $e');
      return null;
    }
  }

  @override
  Future<List<StoredEntry>> listRoot(String dirName) =>
      listIn(p.join(root.path, dirName));

  @override
  Future<List<StoredEntry>> listIn(String dirLocator) async {
    try {
      final dir = Directory(dirLocator);
      if (!await dir.exists()) return const [];
      final out = <StoredEntry>[];
      await for (final e in dir.list()) {
        out.add((
          name: p.basename(e.path),
          locator: e.path,
          isDir: e is Directory,
        ));
      }
      return out;
    } catch (e) {
      log.w('[chapters] list failed for $dirLocator: $e');
      return const [];
    }
  }

  @override
  Future<String?> readNovelIndex(String novelDirLocator) async {
    try {
      final f = File(p.join(novelDirLocator, kChapterIndexFile));
      return await f.exists() ? await f.readAsString() : null;
    } catch (e) {
      log.w('[chapters] index read failed for $novelDirLocator: $e');
      return null;
    }
  }

  @override
  Future<int> usageBytes() async {
    try {
      if (!await _chaptersDir.exists()) return 0;
      var total = 0;
      await for (final e in _chaptersDir.list(recursive: true)) {
        if (e is File) total += await e.length();
      }
      return total;
    } catch (e) {
      log.w('[chapters] usage scan failed: $e');
      return 0;
    }
  }

  @override
  Future<void> deleteAux(String locator) async {
    try {
      final f = File(locator);
      if (await f.exists()) await f.delete();
    } catch (e) {
      log.w('[chapters] aux delete failed: $e');
    }
  }

  @override
  Future<void> deleteAuxAt(List<String> segments) async {
    try {
      final f = File(p.joinAll([root.path, ...segments]));
      if (await f.exists()) await f.delete();
    } catch (e) {
      log.w('[chapters] aux delete failed for ${segments.join("/")}: $e');
    }
  }
}
