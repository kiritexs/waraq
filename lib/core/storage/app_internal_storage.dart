// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Where app-INTERNAL files live — the database, the cookie jar, cached
// covers and plugin icons — and the one-time move that gets them out of
// the user's Documents folder.
//
// All four used to sit in `getApplicationDocumentsDirectory()`. On Windows
// and Linux that is `~/Documents`, which OneDrive Known Folder Backup and
// similar tools sync: the OPEN SQLite file got uploaded and could be
// dehydrated or locked underneath the app, and the cookie jar — which
// holds `cf_clearance`, a live session credential — went to the cloud
// with it. On iOS, where the app enables Files-app sharing, `novel.sqlite`
// and `cookies/` were visible to the user outright. On Android Documents
// is already private, so the move is harmless there and keeps one path.
//
// The user-facing downloads folder is NOT handled here: its default
// `<Documents>/Waraq` is meant to be found and opened.
//
// THE RULE THAT MATTERS: a failed move must never leave the user with an
// empty library while the real one still sits in the old folder. Every
// failure path below falls back to the legacy location, and puts back
// whatever it had already moved.

import 'dart:io';
import 'dart:isolate';
import 'dart:ui' show IsolateNameServer;

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../utils/logger.dart';

/// SQLite's companions to the database file. A `-journal` left by a crash
/// mid-transaction IS part of the database: it is how the next open rolls
/// the half-written transaction back.
const List<String> kSqliteSidecars = ['-journal', '-wal', '-shm'];

/// Forces the cross-volume copy path, which `rename` hides on a single
/// test volume.
@visibleForTesting
bool debugForceCopyFallback = false;

/// Replaces the move of one entry, so a test can make the main file fail
/// AFTER its sidecars have gone.
@visibleForTesting
Future<void> Function(String from, String to)? debugMoveOverride;

/// One resolution per name per process. Covers and icons resolve their
/// folder from several callers at startup; two racing moves of the same
/// folder would see each other's half-finished work.
final Map<String, Future<String>> _resolved = {};

/// The effective path for app-internal [name], moving it out of the
/// legacy Documents folder first if that is where it still is.
Future<String> appInternalPath(
  String name, {
  List<String> sidecarSuffixes = const [],
}) {
  return _resolved[name] ??= () async {
    return resolveInternalPath(
      name,
      legacyRoot: await getApplicationDocumentsDirectory(),
      targetRoot: await _internalRoot(),
      sidecarSuffixes: sidecarSuffixes,
    );
  }();
}

/// [appInternalPath] for a folder, created if it does not exist yet.
Future<Directory> appInternalDirectory(String name) async {
  final dir = Directory(await appInternalPath(name));
  if (!await dir.exists()) await dir.create(recursive: true);
  return dir;
}

/// The private, unsynced per-app folder.
///
/// Windows is the exception: path_provider's "support" directory there is
/// ROAMING AppData, which a managed roaming profile copies between machines
/// at every sign-in — wrong for a database and a cover cache. Its "cache"
/// directory is `%LOCALAPPDATA%\<company>\<product>`, the machine-local
/// folder Microsoft recommends for exactly this. On the other platforms
/// the cache directory really is a cache the OS may clear, so it is never
/// used for the library.
Future<Directory> _internalRoot() => Platform.isWindows
    ? getApplicationCacheDirectory()
    : getApplicationSupportDirectory();

/// [appInternalPath] with the roots supplied, so it can be tested
/// against temporary directories.
@visibleForTesting
Future<String> resolveInternalPath(
  String name, {
  required Directory legacyRoot,
  required Directory targetRoot,
  List<String> sidecarSuffixes = const [],
}) async {
  final targetPath = p.join(targetRoot.path, name);
  final legacyPath = p.join(legacyRoot.path, name);

  // Already moved, or written fresh by this version: the newer of the
  // two always wins, and the old copy is never clobbered.
  if (await _exists(targetPath)) return targetPath;
  // Fresh install — nothing to move.
  if (!await _exists(legacyPath)) return targetPath;

  return _withMoveLock(() async {
    // Re-checked under the lock: whoever held it may just have done this.
    if (await _exists(targetPath)) return targetPath;
    if (!await _exists(legacyPath)) return targetPath;
    return _move(name, legacyPath, targetPath, targetRoot, sidecarSuffixes);
  });
}

Future<String> _move(
  String name,
  String legacyPath,
  String targetPath,
  Directory targetRoot,
  List<String> sidecarSuffixes,
) async {
  final moved = <(String from, String to)>[];
  try {
    await targetRoot.create(recursive: true);
    for (final suffix in sidecarSuffixes) {
      // There is no database at the target, so a sidecar there belongs to
      // nothing. Left in place, SQLite would replay it into the database
      // that is about to arrive.
      final orphan = '$targetPath$suffix';
      if (await _exists(orphan)) await File(orphan).delete();
    }
    // Sidecars FIRST and the main entry LAST, so the main entry's arrival
    // at the target is what marks the move as complete. A crash in the
    // middle leaves the main entry in the legacy folder, and the next
    // launch finishes the job.
    for (final suffix in sidecarSuffixes) {
      final from = '$legacyPath$suffix';
      if (!await _exists(from)) continue;
      final to = '$targetPath$suffix';
      await _moveEntry(from, to);
      moved.add((from, to));
    }
    await _moveEntry(legacyPath, targetPath);
    log.i('[storage] moved $name out of Documents');
    return targetPath;
  } catch (e) {
    // Someone else finished the same move first — another process, or a
    // lock that timed out. The main entry's arrival is the completion
    // mark, and whatever sidecars went went with it: leave them.
    if (await _exists(targetPath) && !await _exists(legacyPath)) {
      return targetPath;
    }
    // The data is still at the legacy path — use it. A library that stays
    // in the old folder for another launch is a nuisance; an empty one is
    // data loss. But first put back the sidecars that already went: a
    // database reopened without its rollback journal keeps a half-written
    // transaction as if it had committed.
    for (final (from, to) in moved.reversed) {
      try {
        await _moveEntry(to, from);
      } catch (e2) {
        log.e('[storage] could not put $to back ($e2)');
      }
    }
    log.w(
      '[storage] could not move $name out of Documents ($e); '
      'keeping it where it is',
    );
    return legacyPath;
  }
}

/// Process-wide, not isolate-wide. On Android the background update job
/// runs in its own Flutter engine in the SAME process as the app, and on
/// the first launch after an upgrade both can reach this at once. Two
/// interleaved moves can each see the other's half-finished work, and the
/// loser would fall back to a legacy path that is about to be empty.
///
/// `IsolateNameServer` registration is an atomic test-and-set visible to
/// every isolate in the process, which is exactly a lock. A holder that
/// died without releasing it would block forever, so waiting is bounded;
/// past that the move goes ahead and the re-checks above and in [_move]
/// catch the rest.
const String _kMoveLockName = 'waraq.app_internal_storage.move';

Future<T> _withMoveLock<T>(Future<T> Function() body) async {
  final port = ReceivePort();
  var held = false;
  try {
    final deadline = DateTime.now().add(const Duration(seconds: 10));
    while (true) {
      held = IsolateNameServer.registerPortWithName(
        port.sendPort,
        _kMoveLockName,
      );
      if (held) break;
      if (DateTime.now().isAfter(deadline)) {
        log.w('[storage] move lock not released; going ahead without it');
        break;
      }
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
    return await body();
  } finally {
    if (held) IsolateNameServer.removePortNameMapping(_kMoveLockName);
    port.close();
  }
}

Future<bool> _exists(String path) async =>
    await FileSystemEntity.type(path) != FileSystemEntityType.notFound;

/// Moves [from] to [to] completely or not at all: an atomic rename where
/// possible, otherwise copy, verify, then delete the original.
Future<void> _moveEntry(String from, String to) async {
  final override = debugMoveOverride;
  if (override != null) return override(from, to);

  final isDir = await FileSystemEntity.isDirectory(from);
  if (!debugForceCopyFallback) {
    try {
      await (isDir ? Directory(from) : File(from)).rename(to);
      return;
    } on FileSystemException {
      // Most often a cross-volume move — OneDrive can redirect Documents
      // onto another drive, and `rename` cannot cross volumes. Copy.
    }
  }

  if (isDir) {
    try {
      await _copyDirectory(Directory(from), Directory(to));
    } catch (_) {
      // A half-copied folder at the target would win on the next launch.
      await _deleteQuietly(to);
      rethrow;
    }
    try {
      await Directory(from).delete(recursive: true);
    } on FileSystemException catch (e) {
      // The complete copy is in place and is what gets used from now on;
      // what is left behind is clutter, not data.
      log.w('[storage] moved $from but could not remove the original ($e)');
    }
    return;
  }

  await _copyFileVerified(File(from), File(to));
  try {
    await File(from).delete();
  } catch (_) {
    // Something still holds the original open — most likely another
    // running copy of the app, still writing to it, so the copy may
    // already be stale. Undo it: the original stays the one in use.
    await _deleteQuietly(to);
    rethrow;
  }
}

/// Copies a file and refuses to report success unless the copy is the
/// same length. Staged under `.part`, so a crash mid-copy never leaves
/// something at [to] that looks finished.
Future<void> _copyFileVerified(File from, File to) async {
  final staged = File('${to.path}.part');
  try {
    await from.copy(staged.path);
    final want = await from.length();
    final got = await staged.length();
    if (got != want) {
      throw FileSystemException(
        'copy truncated ($got of $want bytes)',
        to.path,
      );
    }
    await staged.rename(to.path);
  } catch (_) {
    await _deleteQuietly(staged.path);
    rethrow;
  }
}

Future<void> _copyDirectory(Directory from, Directory to) async {
  await to.create(recursive: true);
  await for (final entity in from.list(followLinks: false)) {
    final dest = p.join(to.path, p.basename(entity.path));
    if (entity is Directory) {
      await _copyDirectory(entity, Directory(dest));
    } else if (entity is File) {
      await _copyFileVerified(entity, File(dest));
    }
  }
}

Future<void> _deleteQuietly(String path) async {
  try {
    final type = await FileSystemEntity.type(path);
    if (type == FileSystemEntityType.directory) {
      await Directory(path).delete(recursive: true);
    } else if (type != FileSystemEntityType.notFound) {
      await File(path).delete();
    }
  } catch (e) {
    log.w('[storage] could not clean up $path ($e)');
  }
}
