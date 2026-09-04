// Persistent, gallery-invisible icon storage for INSTALLED plugins.
//
// Why this exists: `PluginIcon` renders extension icons with a plain,
// uncached `Image.network` — so an installed source's icon re-downloads
// on every rebuild and vanishes the moment the repo that hosts it goes
// offline. Library covers solved the same problem by copying the bytes
// into app storage (see `CoverStorageService`); this does the identical
// thing for plugin icons, keyed by the plugin's string id.
//
// Gallery-invisibility (same three layers as covers): app-internal
// `getApplicationDocumentsDirectory()` (never MediaStore-scanned) + a
// `.nomedia` marker + extensionless filenames.
//
// Filenames are the sha1 hex of the plugin id — plugin ids are arbitrary
// strings (reverse-DNS, slugs) that may contain characters illegal in a
// filename, and sha1 gives a fixed-length, collision-free, filesystem-safe
// key. We only ever ask "is there a file for this id?", so the hash never
// needs reversing.
//
// All operations are best-effort: a failed icon download must never break
// install / uninstall; `PluginIcon` silently falls back to the network
// image (which is what renders today anyway).

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show ValueNotifier;
import 'package:flutter/widgets.dart' show FileImage, PaintingBinding;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../database/database.dart';
import '../database/database_provider.dart';
import '../network/network_providers.dart';
import '../network/url_guard.dart';
import '../utils/logger.dart';
import '../network/guarded_fetch.dart';

/// Resolves the on-disk directory where icons are written. Injected via
/// the constructor so tests can hand in a `Directory.systemTemp`.
typedef PluginIconsDirectoryProvider = Future<Directory> Function();

Future<Directory> _defaultIconsDir() async {
  final docs = await getApplicationDocumentsDirectory();
  final dir = Directory(p.join(docs.path, 'plugin_icons'));
  if (!await dir.exists()) await dir.create(recursive: true);
  return dir;
}

/// Total budget for one icon fetch. Shorter than the repo deadline: an
/// icon is decoration, and the install it blocks has already succeeded.
const Duration kIconFetchDeadline = Duration(seconds: 15);

class PluginIconStorageService {
  PluginIconStorageService({
    required Dio dio,
    PluginIconsDirectoryProvider? directoryProvider,
  }) : _dio = dio,
       _directoryProvider = directoryProvider ?? _defaultIconsDir;

  final Dio _dio;
  final PluginIconsDirectoryProvider _directoryProvider;

  /// Source/extension icons are tiny (a favicon-sized PNG/SVG); anything
  /// past this is a hostile / runaway endpoint, not an icon.
  static const int _maxIconBytes = 4 * 1024 * 1024;

  Directory? _dir;

  /// sha1(id) hex of every plugin id with a saved icon file. Kept in
  /// memory so [localPathFor] is a synchronous map lookup — `PluginIcon`
  /// calls it per icon per build, so it must not touch the filesystem.
  final Set<String> _saved = <String>{};

  /// In-flight saves, keyed by sha1(id). Coalesces the backfill and the
  /// lazy cache-on-first-show so the same icon isn't downloaded twice.
  final Set<String> _inFlight = <String>{};

  /// Bumped whenever the saved set changes (save / remove). `PluginIcon`
  /// listens so an icon persisted DURING a session (install, first show,
  /// backfill) flips the widget from network → local without an app
  /// restart — the `_saved` mutation is otherwise invisible to Riverpod.
  final ValueNotifier<int> revision = ValueNotifier(0);

  /// Filesystem-safe, fixed-length key for an arbitrary plugin id.
  static String _key(String id) => sha1.convert(utf8.encode(id)).toString();

  /// Creates the directory + `.nomedia` marker and indexes existing icon
  /// files. Must complete before any other call (the provider awaits it).
  Future<void> init() async {
    final dir = await _directoryProvider();
    final nomedia = File(p.join(dir.path, '.nomedia'));
    if (!await nomedia.exists()) {
      await nomedia.writeAsBytes(const [], flush: true);
    }
    await for (final entity in dir.list()) {
      if (entity is! File) continue;
      // Filenames are 40-char lowercase sha1 hex — `.nomedia` and orphaned
      // `.tmp` files contain a dot and are skipped.
      final name = p.basename(entity.path);
      if (name.length == 40 && !name.contains('.')) _saved.add(name);
    }
    _dir = dir;
  }

  bool hasIcon(String id) => _saved.contains(_key(id));

  /// Absolute path of the saved icon, or null when none exists.
  /// Synchronous — backed by the in-memory index, no file IO.
  String? localPathFor(String id) {
    final dir = _dir;
    if (dir == null) return null;
    final key = _key(id);
    if (!_saved.contains(key)) return null;
    return p.join(dir.path, key);
  }

  /// Downloads [iconUrl] and persists it for plugin [id]. No-op when an
  /// icon already exists unless [overwrite] (a plugin update may bring a
  /// new icon URL). Atomic tmp+rename write so a crash can't leave a
  /// truncated file that later decodes as corrupt.
  ///
  /// Best-effort by contract: swallows every failure — callers never need
  /// a try/catch and the UI falls back to the network image.
  Future<void> saveIcon({
    required String id,
    required String iconUrl,
    bool overwrite = false,
    Set<String> trustedHosts = const {},
  }) async {
    final dir = _dir;
    if (dir == null || iconUrl.isEmpty) return;
    final key = _key(id);
    if (!overwrite && _saved.contains(key)) return;
    if (_inFlight.contains(key)) return;
    // Icon URLs come from plugin repo manifests — same SSRF rules as any
    // other plugin-driven fetch.
    final rejection = pluginUrlRejectionReason(
      iconUrl,
      trustedHosts: trustedHosts,
    );
    if (rejection != null) {
      log.w('[plugin-icons] $id: URL rejected — $rejection ($iconUrl)');
      return;
    }
    _inFlight.add(key);
    try {
      // Guarded: manifest icon URLs are attacker-influenced, and the
      // guard must be re-run on every redirect hop.
      // Deadline + cancel, for the same reason the manifest and plugin
      // fetches have one: dio's `receiveTimeout` is a per-byte-event idle
      // timeout, not a total budget, so a host that dribbles bytes keeps
      // this alive indefinitely. Install AWAITS this, so without a
      // deadline a slow icon leaves the Install button spinning after the
      // plugin itself is already installed — and `_inFlight` stays set,
      // silently skipping every later icon save for this plugin.
      final token = CancelToken();
      final timer = Timer(
        kIconFetchDeadline,
        () => token.cancel('Waraq: icon fetch deadline'),
      );
      final Response<List<int>> resp;
      try {
        resp = await guardedFetch<List<int>>(
          _dio,
          iconUrl,
          cancelToken: token,
          options: Options(
            responseType: ResponseType.bytes,
            extra: {'pluginId': id},
          ),
          trustedHosts: trustedHosts,
        );
      } finally {
        timer.cancel();
      }
      final bytes = resp.data;
      // Content-type is logged so a mis-served icon (e.g. an HTML error /
      // redirect page arriving as `text/html`) is diagnosable — those bytes
      // save fine but `Image.file` can't decode them, which reads as "works
      // online, glyph offline".
      final contentType = resp.headers.value('content-type');
      if (bytes == null || bytes.isEmpty) {
        log.w('[plugin-icons] $id: empty response (ct=$contentType) $iconUrl');
        return;
      }
      if (bytes.length > _maxIconBytes) {
        log.w('[plugin-icons] $id: body too large (${bytes.length} B)');
        return;
      }
      final file = File(p.join(dir.path, key));
      // Unique tmp name per write so two concurrent saves for the same id
      // don't clobber each other's temp file mid-write.
      final tmp = File('${file.path}.${_tmpSeq++}.tmp');
      await tmp.writeAsBytes(bytes, flush: true);
      // `File.rename` onto an EXISTING dest throws on Windows — delete the
      // stale file first, then rename (matches CoverStorageService).
      if (await file.exists()) await file.delete();
      await tmp.rename(file.path);
      _saved.add(key);
      // ImageCache keys FileImage by path, so an in-place overwrite would
      // keep serving the OLD bytes — evict so new art renders.
      _evict(file);
      revision.value++;
      log.d('[plugin-icons] saved $id (${bytes.length} B, ct=$contentType)');
    } catch (e) {
      log.w('[plugin-icons] failed to save icon for $id: $e');
    } finally {
      _inFlight.remove(key);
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

  /// Deletes the saved icon for plugin [id] (uninstall). Best-effort; a
  /// missing file is not an error.
  Future<void> removeIcon(String id) async {
    final dir = _dir;
    if (dir == null) return;
    final key = _key(id);
    final had = _saved.remove(key);
    if (had) revision.value++;
    try {
      final f = File(p.join(dir.path, key));
      _evict(f);
      if (await f.exists()) await f.delete();
    } catch (_) {
      // Index entry already gone — a stray file just wastes a few KB.
    }
  }
}

/// Initialized service. Errors (e.g. `path_provider` missing in widget
/// tests) leave the provider in error state — every consumer reads via
/// `valueOrNull` and degrades to network icons.
final pluginIconStorageProvider = FutureProvider<PluginIconStorageService>((
  ref,
) async {
  final dio = await ref.watch(dioProvider.future);
  final service = PluginIconStorageService(dio: dio);
  await service.init();
  // One-shot backfill: plugins installed before icon persistence landed
  // have no saved file. Fire-and-forget + gently paced so it never
  // competes with user-visible fetches. (In widget tests `init()` throws
  // — no path_provider — so this line is never reached and schedules no
  // timers.)
  final db = ref.watch(databaseProvider);
  unawaited(_backfillPluginIcons(db, service));
  return service;
});

Future<void> _backfillPluginIcons(
  AppDatabase db,
  PluginIconStorageService service,
) async {
  try {
    final plugins = await db.select(db.plugins).get();
    final needing = [
      for (final plugin in plugins)
        if ((plugin.iconPath ?? '').isNotEmpty && !service.hasIcon(plugin.id))
          plugin,
    ];
    log.d(
      '[plugin-icons] backfill: ${plugins.length} installed, '
      '${needing.length} need caching',
    );
    for (final plugin in needing) {
      await service.saveIcon(
        id: plugin.id,
        iconUrl: plugin.iconPath!,
        trustedHosts: trustedHostsFor(plugin.repoUrl),
      );
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    log.d('[plugin-icons] backfill done');
  } catch (e) {
    log.w('[plugin-icons] backfill aborted: $e');
  }
}
