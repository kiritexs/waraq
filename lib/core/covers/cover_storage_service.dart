// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Persistent, gallery-invisible cover storage for LIBRARY novels.
//
// Why this exists: `NovelCover` renders via `cached_network_image`,
// whose cache lives in the OS temp dir and can be evicted at any time —
// so a library novel's cover could vanish offline. Library covers are
// therefore copied into app storage at add-to-library time (and
// refreshed when the source updates the cover URL), Mihon-style.
//
// Why the OS gallery never sees them (three layers, best practice per
// Android docs + how Tachiyomi/Mihon ship it):
//   1. **App-internal storage** — `appInternalDirectory` (see
//      `app_internal_storage.dart`) maps to `/data/user/0/<pkg>/...` on
//      Android, which MediaStore NEVER scans, and to the private,
//      unsynced app folder elsewhere.
//   2. **`.nomedia` marker** — written into the covers directory at
//      init. If the directory is ever relocated to shared/external
//      storage (e.g. a future "store on SD card" option), any media
//      scanner that walks it skips the whole folder.
//   3. **Extensionless filenames** — covers are saved as `<novelId>`
//      with no `.jpg`/`.png` suffix, so nothing pattern-matches as an
//      image even in a file manager. Flutter's `Image.file` decodes by
//      content, not extension, so rendering is unaffected.
//
// All operations are best-effort: a failed cover download must never
// break add-to-library / refresh; the UI silently falls back to the
// network image (which is what renders today anyway).

import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/widgets.dart' show FileImage, PaintingBinding;
import 'package:flutter/foundation.dart' show ValueNotifier;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../database/database.dart';
import '../database/database_provider.dart';
import '../network/network_providers.dart';
import '../network/url_guard.dart';
import '../storage/app_internal_storage.dart';
import '../utils/logger.dart';
import '../network/guarded_fetch.dart';

/// Resolves the on-disk directory where covers are written. Injected
/// via the constructor so tests hand in a `Directory.systemTemp`.
typedef CoversDirectoryProvider = Future<Directory> Function();

Future<Directory> _defaultCoversDir() => appInternalDirectory('covers');

class CoverStorageService {
  CoverStorageService({
    required Dio dio,
    CoversDirectoryProvider? directoryProvider,
  }) : _dio = dio,
       _directoryProvider = directoryProvider ?? _defaultCoversDir;

  final Dio _dio;
  final CoversDirectoryProvider _directoryProvider;

  /// Covers are small (a few hundred KB); anything past this is a
  /// hostile/runaway endpoint, not a book cover.
  static const int _maxCoverBytes = 8 * 1024 * 1024;

  Directory? _dir;

  /// novelIds that have a saved cover file. Kept in memory so
  /// [localPathFor] is a synchronous map lookup — `NovelCover` calls it
  /// per card per build, so it must not touch the filesystem.
  final Set<int> _saved = <int>{};

  /// Bumped whenever the saved set changes (save / remove). `NovelCover`
  /// listens so a cover persisted DURING a session (add-to-library,
  /// refresh, backfill) flips the card from network → local without an
  /// app restart — the `_saved` mutation is otherwise invisible to
  /// Riverpod (the service instance never changes, so `ref.watch` of the
  /// provider never re-fires).
  final ValueNotifier<int> revision = ValueNotifier(0);

  /// Creates the directory + `.nomedia` marker and indexes existing
  /// cover files. Must complete before any other call (the provider
  /// below awaits it).
  Future<void> init() async {
    final dir = await _directoryProvider();
    final nomedia = File(p.join(dir.path, '.nomedia'));
    if (!await nomedia.exists()) {
      await nomedia.writeAsBytes(const [], flush: true);
    }
    // Async listing — a large library (hundreds of covers) shouldn't
    // block the platform thread at startup with a synchronous walk.
    await for (final entity in dir.list()) {
      if (entity is! File) continue;
      // Filenames are bare novelIds — `.nomedia` and orphaned `.tmp`
      // files fail the parse and are skipped.
      final id = int.tryParse(p.basename(entity.path));
      if (id != null) _saved.add(id);
    }
    _dir = dir;
  }

  bool hasCover(int novelId) => _saved.contains(novelId);

  /// Absolute path of the saved cover, or null when none exists.
  /// Synchronous — backed by the in-memory index, no file IO.
  String? localPathFor(int novelId) {
    final dir = _dir;
    if (dir == null || !_saved.contains(novelId)) return null;
    return p.join(dir.path, '$novelId');
  }

  /// Downloads [coverUrl] and persists it for [novelId]. No-op when a
  /// cover already exists unless [overwrite] (used when a refresh
  /// brings a NEW cover URL). Atomic tmp+rename write so a crash can't
  /// leave a truncated file that later decodes as corrupt.
  ///
  /// Best-effort by contract: swallows every failure (bad URL, network
  /// down, oversized body) — callers never need a try/catch and the UI
  /// falls back to the network image.
  Future<void> saveCover({
    required int novelId,
    required String coverUrl,
    String? sourceId,
    bool overwrite = false,
  }) async {
    final dir = _dir;
    if (dir == null || coverUrl.isEmpty) return;
    if (!overwrite && _saved.contains(novelId)) return;
    // Cover URLs come from plugin-scraped pages — same SSRF rules as
    // any other plugin-driven fetch.
    if (pluginUrlRejectionReason(coverUrl) != null) return;
    try {
      // Guarded: the URL comes from a plugin-scraped page, and the guard
      // must be re-run on every redirect hop (a 302 used to slip past it).
      final resp = await guardedFetch<List<int>>(
        _dio,
        coverUrl,
        options: Options(
          responseType: ResponseType.bytes,
          extra: {if (sourceId != null) 'pluginId': sourceId},
        ),
      );
      await saveCoverBytes(novelId: novelId, bytes: resp.data);
    } catch (e) {
      log.w('[covers] failed to save cover for novel $novelId: $e');
    }
  }

  /// Persists already-in-hand cover bytes.
  ///
  /// Split out from [saveCover] so callers that ALREADY have the image
  /// — a local novel's `cover.jpg`, read through the storage abstraction
  /// — don't have to invent a URL for it. On Android that file is a
  /// `content://` document the image widgets cannot open directly, so
  /// copying it here is what makes local covers render at all.
  Future<void> saveCoverBytes({
    required int novelId,
    required List<int>? bytes,
  }) async {
    final dir = _dir;
    if (dir == null) return;
    if (bytes == null || bytes.isEmpty || bytes.length > _maxCoverBytes) {
      return;
    }
    try {
      final file = File(p.join(dir.path, '$novelId'));
      // Unique tmp name per write so two concurrent saves for the SAME
      // novelId (e.g. add-to-library + a details refresh firing
      // together) don't clobber each other's temp file mid-write.
      final tmp = File('${file.path}.${_tmpSeq++}.tmp');
      await tmp.writeAsBytes(bytes, flush: true);
      // `File.rename` to an EXISTING destination throws on Windows
      // (MoveFile without REPLACE_EXISTING), which silently dropped every
      // overwrite-on-refresh. Delete the stale file first, then rename.
      if (await file.exists()) {
        await file.delete();
      }
      await tmp.rename(file.path);
      _saved.add(novelId);
      // Flutter's ImageCache keys FileImage by path, so an in-place
      // overwrite would keep serving the OLD decoded bytes. Evict so the
      // new art actually renders. Best-effort (no binding in some tests).
      _evict(file);
      revision.value++;
    } catch (e) {
      log.w('[covers] failed to write cover bytes for novel $novelId: $e');
    }
  }

  int _tmpSeq = 0;

  void _evict(File file) {
    try {
      PaintingBinding.instance.imageCache.evict(FileImage(file));
    } catch (_) {
      // No painting binding (pure-Dart test) — nothing decoded to evict.
    }
  }

  /// Deletes the saved cover for [novelId] (remove-from-library).
  /// Best-effort; a missing file is not an error.
  Future<void> removeCover(int novelId) async {
    final dir = _dir;
    if (dir == null) return;
    final had = _saved.remove(novelId);
    if (had) revision.value++;
    try {
      final f = File(p.join(dir.path, '$novelId'));
      _evict(f);
      if (await f.exists()) await f.delete();
    } catch (_) {
      // The index entry is already gone — a stray file just wastes a
      // few hundred KB until the next save overwrites it.
    }
  }
}

/// Initialized service. Errors (e.g. `path_provider` missing in widget
/// tests) leave the provider in error state — every consumer reads via
/// `valueOrNull` / try-catch and degrades to network covers.
final coverStorageProvider = FutureProvider<CoverStorageService>((ref) async {
  final dio = await ref.watch(dioProvider.future);
  final service = CoverStorageService(dio: dio);
  await service.init();
  // One-shot backfill: libraries created before cover persistence
  // landed have novels with no saved file. Fire-and-forget + gently
  // paced so it never competes with user-visible fetches.
  final db = ref.watch(databaseProvider);
  unawaited(_backfillLibraryCovers(db, service));
  return service;
});

Future<void> _backfillLibraryCovers(
  AppDatabase db,
  CoverStorageService service,
) async {
  try {
    final novels = await (db.select(
      db.novels,
    )..where((t) => t.inLibrary.equals(true))).get();
    for (final novel in novels) {
      final url = novel.coverUrl;
      if (url == null || url.isEmpty || service.hasCover(novel.id)) continue;
      await service.saveCover(
        novelId: novel.id,
        coverUrl: url,
        sourceId: novel.sourceId,
      );
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
  } catch (e) {
    log.w('[covers] backfill aborted: $e');
  }
}
