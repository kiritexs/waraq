// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Your own novels, read without any extension installed.
//
// Drop a folder of `.txt` files into `local/` inside the storage folder
// and it becomes a novel in the library:
//
//   local/
//     The Iron Vow/
//       cover.jpg            (optional)
//       details.json         (optional: author, description, status)
//       01 - The Forge.txt
//       02 - Sparks.txt
//
// WHY THIS EXISTS
// ---------------
// Without it the app is useless until the user finds a repo, adds it,
// and installs a plugin — a cold start with nothing to read. It also
// covers everything the plugin model structurally cannot: a novel that
// was never on a scrapeable site, one the user wrote or translated
// themselves, or one whose source has since died.
//
// Mihon ships the same idea as a pseudo-"Local source"; this is the
// prose equivalent, using folder names instead of ComicInfo.xml.
//
// HOW IT FITS THE REST OF THE APP
// -------------------------------
// Imported novels are ordinary rows with `sourceId = kLocalSourceId`,
// and each chapter gets a `done` download row pointing at its file. So
// the reader, the library, search, categories and history all work
// unchanged — a local chapter is simply one that is already downloaded,
// which is exactly what it is.
//
// The consequence to be careful about: those files belong to the USER,
// not to us. Anything that deletes downloads has to leave them alone —
// see the guards in `DownloadService`.

import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/covers/cover_storage_service.dart';
import '../../../core/database/chapter_repository.dart';
import '../../../core/database/database.dart';
import '../../../core/database/database_provider.dart';
import '../../../core/utils/logger.dart';
import '../../downloads/data/chapter_store.dart';
import '../../downloads/data/storage_location_service.dart';

/// Source id for novels that came from the user's own files.
///
/// A real value rather than null so every existing query, filter and
/// grouping keeps working without a special case.
const String kLocalSourceId = 'local';

/// Folder under the storage root that holds them.
const String kLocalDirName = 'local';

/// Chapter file types we accept. Deliberately narrow: these are the two
/// that hold plain prose we can render. An `.epub` needs unpacking and
/// is a separate feature.
const Set<String> kLocalChapterExtensions = {'.txt', '.md'};

/// Image types accepted as a cover.
///
/// Matched against ANY file whose base name is `cover`, case-insensitive
/// — Mihon does the same, and insisting on `cover.jpg` exactly would
/// reject the perfectly reasonable `Cover.png` someone actually has.
const Set<String> kLocalCoverExtensions = {
  '.jpg',
  '.jpeg',
  '.png',
  '.webp',
  '.gif',
  '.bmp',
};

/// What a local scan changed.
typedef LocalScanResult = ({int novels, int chapters});

const LocalScanResult emptyLocalScan = (novels: 0, chapters: 0);

/// How often the AUTOMATIC sweep may walk the folder.
///
/// It runs on every return to the app, and on Android the folder is a SAF
/// tree where every directory listing is a round trip to another process,
/// so a big `local/` folder cost real work on every app switch. Kept in
/// memory on purpose: the first return after a cold start always scans.
/// The Scan button on the Local source screen ignores it.
const Duration kLocalRescanInterval = Duration(minutes: 10);

class LocalLibraryService {
  LocalLibraryService({
    required AppDatabase db,
    required ChapterStore store,
    CoverStorageService? covers,
    DateTime Function()? clock,
  }) : _db = db,
       _store = store,
       _covers = covers,
       _clock = clock ?? DateTime.now;

  final AppDatabase _db;
  final DateTime Function() _clock;
  DateTime? _lastScanAt;

  /// Everything goes through the store rather than `dart:io`, because on
  /// Android the folder is a SAF tree that `dart:io` cannot open at all
  /// — and Android is precisely where users manage files by hand.
  final ChapterStore _store;

  /// Optional: covers are a nicety, and the service is unavailable in
  /// environments without `path_provider` (tests). Null simply means the
  /// novel shows its title-initials placeholder.
  final CoverStorageService? _covers;

  /// Imports every folder under `local/`.
  ///
  /// Idempotent: re-running updates existing novels in place rather than
  /// duplicating them, because it runs automatically and a duplicate per
  /// sweep would be unusable within a day.
  Future<LocalScanResult> scan() async {
    if (!_store.isReady) return emptyLocalScan;
    _lastScanAt = _clock();

    var novels = 0;
    var chapters = 0;
    try {
      for (final entry in await _store.listRoot(kLocalDirName)) {
        if (!entry.isDir) continue;
        // Dot-folders are conventionally hidden/system (`.thumbnails`,
        // `.trashed-…` on Android). Mihon skips them for the same reason.
        if (entry.name.startsWith('.')) continue;
        final added = await _importFolder(entry);
        if (added == null) continue;
        novels++;
        chapters += added;
      }
    } catch (e) {
      log.w('[local] scan failed: $e');
    }
    return (novels: novels, chapters: chapters);
  }

  /// [scan], unless one ran within [kLocalRescanInterval]. For the
  /// automatic sweep on app resume.
  Future<LocalScanResult> scanIfStale() async {
    final last = _lastScanAt;
    if (last != null && _clock().difference(last) < kLocalRescanInterval) {
      return emptyLocalScan;
    }
    return scan();
  }

  /// Imports one novel folder. Returns the chapter count, or null when
  /// the folder holds nothing readable.
  Future<int?> _importFolder(StoredEntry folder) async {
    final title = folder.name;
    final entries = await _store.listIn(folder.locator);
    final files = entries.where((e) {
      if (e.isDir || e.name.startsWith('.')) return false;
      final dot = e.name.lastIndexOf('.');
      if (dot < 0) return false;
      return kLocalChapterExtensions.contains(
        e.name.substring(dot).toLowerCase(),
      );
    }).toList()..sort((a, b) => _naturalCompare(a.name, b.name));

    // A folder with no readable chapters is not a novel — silently
    // skipping beats creating an empty library entry the user then has
    // to work out how to remove.
    if (files.isEmpty) return null;

    // The folder NAME is the identity. It is also the title, which means
    // renaming the folder renames the novel and keeps its reading
    // progress — the behaviour anyone managing files by hand expects.
    final url = 'local:$title';
    final meta = await _readDetails(entries);

    await _db
        .into(_db.novels)
        .insert(
          NovelsCompanion.insert(
            sourceId: kLocalSourceId,
            url: url,
            title: title,
            author: Value(meta?['author'] as String?),
            artist: Value(meta?['artist'] as String?),
            description: Value(meta?['description'] as String?),
            status: Value(meta?['status'] as String?),
            genres: Value(_encodeGenres(meta?['genres'] ?? meta?['genre'])),
            // No coverUrl: the art is COPIED into the cover store by
            // `_saveCover` and rendered from there by novel id. On
            // Android the folder file is a `content://` document the
            // image widgets cannot open, so pointing at it would render
            // nothing.
            language: Value(meta?['language'] as String?),
            inLibrary: const Value(true),
            dateAdded: Value(DateTime.now()),
            dateAddedToLibrary: Value(DateTime.now()),
          ),
          onConflict: DoUpdate(
            (_) => NovelsCompanion(
              title: Value(title),
              author: Value(meta?['author'] as String?),
              artist: Value(meta?['artist'] as String?),
              description: Value(meta?['description'] as String?),
              status: Value(meta?['status'] as String?),
              genres: Value(_encodeGenres(meta?['genres'] ?? meta?['genre'])),
            ),
            // Match the natural key, not the autoincrement id — that is
            // what makes a re-scan update rather than duplicate.
            target: [_db.novels.sourceId, _db.novels.url],
          ),
        );

    // NEVER trust the id an upsert returns. Drift documents it as
    // "inaccurate when onConflict is set and the insert behaved like an
    // update", because SQLite does not advance `last_insert_rowid` on
    // the DO UPDATE path — it hands back whatever was inserted LAST on
    // this connection, which is some unrelated novel.
    //
    // The old `novelId == 0 ? lookup : novelId` guard only fired on a
    // connection that had never inserted anything, i.e. essentially
    // never. On a real device the rescan runs on every
    // AppLifecycleState.resumed, and every run either hit a foreign-key
    // violation that `scan()`'s catch swallowed (local library silently
    // stops importing, forever) or — worse — resolved to a real but
    // DIFFERENT novel and grafted this book's chapters onto it, pruning
    // that novel's own chapters, repointing its downloads at these
    // `.txt` files and overwriting its cover. All silently.
    //
    // The lookup is one indexed query against the natural key. Paying
    // it unconditionally is the entire fix.
    final resolvedId = await _novelIdFor(url);
    if (resolvedId == null) return null;

    // Reuse the shared upsert so local chapters get the same
    // reading-state preservation and chapter-number derivation as any
    // other source.
    await upsertChapters(_db, resolvedId, [
      for (final f in files)
        {'url': 'local:$title/${f.name}', 'name': _chapterTitle(f.name)},
    ], novelTitle: title);

    await _linkFiles(resolvedId, files, title);
    await _saveCover(resolvedId, entries);
    return files.length;
  }

  /// Points each chapter at its file via a `done` download row, so the
  /// reader loads it straight from disk and never asks for a plugin
  /// that does not exist.
  Future<void> _linkFiles(
    int novelId,
    List<StoredEntry> files,
    String title,
  ) async {
    final rows = await (_db.select(
      _db.chapters,
    )..where((t) => t.novelId.equals(novelId))).get();
    final idByUrl = {for (final c in rows) c.url: c.id};

    // What is already linked, read once, so a rescan that finds nothing
    // new writes nothing. This runs on every return to the app: it used to
    // upsert every row every time — one awaited round trip to the database
    // isolate per file, thousands for a big folder — and each write woke
    // every query watching downloads, for no change at all.
    final linked = <int, DownloadEntity>{
      for (final r in await (_db.select(_db.downloads).join([
        innerJoin(
          _db.chapters,
          _db.chapters.id.equalsExp(_db.downloads.chapterId),
        ),
      ])..where(_db.chapters.novelId.equals(novelId))).get())
        r.readTable(_db.downloads).chapterId: r.readTable(_db.downloads),
    };
    final changed = <(int chapterId, String locator)>[
      for (final f in files)
        if (idByUrl['local:$title/${f.name}'] case final id?)
          if (linked[id]?.status != 'done' ||
              linked[id]?.localPath != f.locator)
            (id, f.locator),
    ];
    if (changed.isEmpty) return;

    final now = DateTime.now();
    await _db.batch((b) {
      for (final (id, locator) in changed) {
        b.insert(
          _db.downloads,
          DownloadsCompanion.insert(
            chapterId: id,
            status: 'done',
            localPath: Value(locator),
            completedAt: Value(now),
          ),
          onConflict: DoUpdate(
            (_) => DownloadsCompanion(
              status: const Value('done'),
              localPath: Value(locator),
            ),
            target: [_db.downloads.chapterId],
          ),
        );
      }
    });
  }

  /// Copies `cover.*` out of the folder into the app's cover store.
  ///
  /// COPIED rather than referenced: on Android the file is a
  /// `content://` document that the image widgets cannot open, and the
  /// cover store already keys files by novel id, which every existing
  /// cover widget knows how to render. Best-effort — a missing or
  /// unreadable cover just leaves the title-initials placeholder.
  Future<void> _saveCover(int novelId, List<StoredEntry> entries) async {
    final covers = _covers;
    if (covers == null) return;
    // Don't re-copy on every sweep; the folder is the user's to change,
    // but re-reading an image hourly for no reason is pure waste.
    if (covers.hasCover(novelId)) return;

    final cover = entries.where((e) {
      if (e.isDir) return false;
      final dot = e.name.lastIndexOf('.');
      if (dot <= 0) return false;
      return e.name.substring(0, dot).toLowerCase() == 'cover' &&
          kLocalCoverExtensions.contains(e.name.substring(dot).toLowerCase());
    }).firstOrNull;
    if (cover == null) return;

    try {
      await covers.saveCoverBytes(
        novelId: novelId,
        bytes: await _store.readBytes(cover.locator),
      );
    } catch (e) {
      log.w('[local] cover import failed: $e');
    }
  }

  /// `genres` may be a list or a comma-separated string — accept both,
  /// since a hand-written file will use whichever felt natural.
  static String? _encodeGenres(Object? raw) {
    final List<String> list;
    if (raw is List) {
      list = raw.map((e) => '$e'.trim()).where((e) => e.isNotEmpty).toList();
    } else if (raw is String) {
      list = raw
          .split(',')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();
    } else {
      return null;
    }
    return list.isEmpty ? null : jsonEncode(list);
  }

  Future<int?> _novelIdFor(String url) async {
    final row =
        await (_db.select(_db.novels)..where(
              (t) => t.sourceId.equals(kLocalSourceId) & t.url.equals(url),
            ))
            .getSingleOrNull();
    return row?.id;
  }

  /// Optional `details.json` — everything in it is optional too, and a
  /// malformed file costs metadata rather than the whole novel.
  Future<Map<String, dynamic>?> _readDetails(List<StoredEntry> entries) async {
    try {
      final f = entries
          .where((e) => !e.isDir && e.name.toLowerCase() == 'details.json')
          .firstOrNull;
      if (f == null) return null;
      // `readChapter` is just "read this locator as text" — the name is
      // historical, and reusing it keeps one read path per backend.
      final raw = await _store.readChapter(f.locator);
      if (raw == null) return null;
      final decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic> ? decoded : null;
    } catch (e) {
      log.w('[local] details.json unreadable: $e');
      return null;
    }
  }

  /// `01 - The Forge.txt` -> `The Forge`; `Chapter 3.txt` -> `Chapter 3`.
  static String _chapterTitle(String fileName) {
    final dot = fileName.lastIndexOf('.');
    var n = dot > 0 ? fileName.substring(0, dot) : fileName;
    final bare = n;
    // Strip a leading ordering prefix only when a separator follows, so
    // a chapter genuinely titled "1984" keeps its name.
    n = n.replaceFirst(RegExp(r'^\d+\s*[-–—.)]\s*'), '');
    return n.trim().isEmpty ? bare : n.trim();
  }

  /// Orders `2.txt` before `10.txt`.
  ///
  /// A plain string sort puts chapter 10 before chapter 2, which for a
  /// folder of numbered files is the difference between a readable novel
  /// and a shuffled one.
  static int _naturalCompare(String a, String b) {
    final ra = RegExp(r'\d+|\D+');
    final pa = ra.allMatches(a.toLowerCase()).map((m) => m[0]!).toList();
    final pb = ra.allMatches(b.toLowerCase()).map((m) => m[0]!).toList();
    for (var i = 0; i < pa.length && i < pb.length; i++) {
      final na = int.tryParse(pa[i]);
      final nb = int.tryParse(pb[i]);
      final cmp = (na != null && nb != null)
          ? na.compareTo(nb)
          : pa[i].compareTo(pb[i]);
      if (cmp != 0) return cmp;
    }
    return pa.length.compareTo(pb.length);
  }
}

/// Resolves the service against whatever storage the user chose — a
/// filesystem path on desktop/iOS, a SAF tree on Android. Both are
/// reached through the same store interface.
final localLibraryServiceProvider = FutureProvider<LocalLibraryService>((
  ref,
) async {
  CoverStorageService? covers;
  try {
    covers = await ref.watch(coverStorageProvider.future);
  } catch (_) {
    // No path_provider (widget tests) — import still works, without art.
  }
  return LocalLibraryService(
    db: ref.watch(databaseProvider),
    store: await ref.watch(chapterStoreProvider.future),
    covers: covers,
  );
});
