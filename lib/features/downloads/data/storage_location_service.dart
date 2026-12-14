// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Resolves WHERE the app keeps user-visible files (downloaded chapters and
// backups), and owns the platform-specific picker for changing it.
//
// Per platform:
//   * Android — a folder the user picks via SAF. Nothing is written until
//     they choose one, because there is no writable, user-visible default
//     on modern Android: `/Android/data` is hidden from file managers and
//     wiped on uninstall, and the alternatives (`MANAGE_EXTERNAL_STORAGE`,
//     MediaStore) are respectively a Play-policy rejection / a bad fit for
//     an app running untrusted plugin JS, and un-reattachable after a
//     reinstall. See `saf_chapter_store.dart`.
//   * iOS — the app's own Documents directory. There is no user filesystem
//     to pick from, but that directory IS browsable in the Files app once
//     `UIFileSharingEnabled` + `LSSupportsOpeningDocumentsInPlace` are set,
//     so chapters are still readable and copyable.
//   * Desktop — any folder, defaulting to `<Documents>/Waraq`.

import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:saf_util/saf_util.dart';

import '../../../core/settings/app_settings_service.dart';
import '../../../core/utils/logger.dart';
import 'chapter_store.dart';
import 'local_chapter_store.dart';
import 'saf_chapter_store.dart';

/// Holds either an absolute directory path (local backends) or a SAF tree
/// URI (Android). Opaque to everything except this service.
const String kStorageRootKey = 'storage_root';

/// Folder name created inside the user's Documents on desktop.
const String kDesktopFolderName = 'Waraq';

/// Sub-folder for backups inside the chosen location.
const String kBackupsDirName = 'backups';

class StorageLocationService {
  StorageLocationService(this._settings, {SafUtil? safUtil})
    : _safUtil = safUtil ?? SafUtil();

  final AppSettingsService _settings;
  final SafUtil _safUtil;

  /// True where choosing a folder is required before anything can be
  /// written — i.e. Android, which has no usable default.
  bool get requiresPicker =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// True where the user is ALLOWED to change the folder. iOS has exactly
  /// one possible location, so the picker is hidden there.
  bool get supportsPicker =>
      requiresPicker ||
      (!kIsWeb &&
          (defaultTargetPlatform == TargetPlatform.windows ||
              defaultTargetPlatform == TargetPlatform.linux ||
              defaultTargetPlatform == TargetPlatform.macOS));

  Future<String?> savedRoot() async {
    final raw = await _settings.get(kStorageRootKey);
    return (raw == null || raw.isEmpty) ? null : raw;
  }

  Future<void> setRoot(String root) => _settings.set(kStorageRootKey, root);

  /// Builds the store for the current platform + saved location.
  Future<ChapterStore> store() async {
    final saved = await savedRoot();
    if (requiresPicker) {
      // Verify the grant still holds — the user can revoke a SAF
      // permission from system settings, or delete the folder outright.
      if (saved != null && !await _treeStillGranted(saved)) {
        log.w('[storage] saved folder is no longer accessible: $saved');
        return SafChapterStore(treeUri: null, util: _safUtil);
      }
      return SafChapterStore(treeUri: saved, util: _safUtil);
    }
    return LocalChapterStore(Directory(saved ?? await _defaultLocalRoot()));
  }

  Future<bool> _treeStillGranted(String treeUri) async {
    try {
      return await _safUtil.exists(treeUri, true);
    } catch (_) {
      return false;
    }
  }

  Future<String> _defaultLocalRoot() async {
    final docs = await getApplicationDocumentsDirectory();
    // iOS: the Documents root IS the app's folder in the Files app, so a
    // nested `Waraq/` would just read as "Waraq > Waraq".
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
      return docs.path;
    }
    return p.join(docs.path, kDesktopFolderName);
  }

  /// Opens the platform folder picker and persists the choice.
  /// Returns the new root, or null when the user cancelled.
  /// Throws on a genuine failure. Returning null means the user
  /// CANCELLED, and only that.
  ///
  /// This used to swallow everything into null, which made a broken
  /// picker indistinguishable from a deliberate back-out — the same
  /// silent-nothing this method was just fixed for. It is not
  /// hypothetical: on Linux `file_picker` goes through the XDG desktop
  /// portal and throws when there is none, and on Windows the COM dialog
  /// can fail to instantiate. Both callers already have a catch
  /// with a localized error toast; those branches were unreachable.
  Future<String?> pick({String? dialogTitle}) async {
    // Belt and braces: iOS hides the button, but reaching here by API
    // would open a document picker whose security-scoped path is invalid
    // after relaunch — and `setRoot` would persist it.
    if (!supportsPicker) return null;
    try {
      if (requiresPicker) {
        final dir = await _safUtil.pickDirectory(
          writePermission: true,
          // Without this the grant dies with the process and every later
          // read/write fails silently after a restart.
          persistablePermission: true,
        );
        if (dir == null) return null;
        await setRoot(dir.uri);
        return dir.uri;
      }
      // Desktop: a plain directory path is enough.
      final picked = await _pickLocalDirectory(dialogTitle: dialogTitle);
      if (picked == null) return null;
      await setRoot(picked);
      return picked;
    } catch (e) {
      log.w('[storage] folder pick failed: $e');
      rethrow;
    }
  }

  /// Test seam ONLY. Leave it null and the real dialog is used.
  ///
  /// This used to be the only implementation — the field was null unless
  /// a screen assigned it, and exactly one screen did (Settings →
  /// Downloads). So on Windows, Linux and macOS the FIRST-RUN storage
  /// step offered a "Choose folder" button that silently did nothing:
  /// `pick()` fell through to a null picker, returned null, and every
  /// caller reads null as "the user cancelled". Worse, the service is a
  /// plain `Provider` and therefore shared, so whether onboarding worked
  /// depended on whether the user had visited Settings first.
  ///
  /// The real implementation lives here now, next to the SAF branch it
  /// mirrors — a picker is the service's job, not a screen's.
  @visibleForTesting
  Future<String?> Function()? localDirectoryPicker;

  Future<String?> _pickLocalDirectory({String? dialogTitle}) async {
    final injected = localDirectoryPicker;
    if (injected != null) return injected();
    final dir = await FilePicker.pickDirectory(dialogTitle: dialogTitle);
    if (dir == null) return null;
    // Desktop answers with a directory `file:` URI, which ends in a
    // separator. A saved root has always been a plain path without one
    // (`D:\Books\Waraq`, not `D:\Books\Waraq\`), and picking the same
    // folder again must store the same string. The path style follows
    // the platform the URI was built for, as file_picker does.
    final windows = defaultTargetPlatform == TargetPlatform.windows;
    return (windows ? p.windows : p.posix).normalize(
      dir.toFilePath(windows: windows),
    );
  }

  /// Human-readable description of the current location for the UI.
  Future<String> displayLocation() async {
    final s = await store();
    return s.displayLocation;
  }
}

final storageLocationServiceProvider = Provider<StorageLocationService>((ref) {
  return StorageLocationService(ref.watch(appSettingsServiceProvider));
});

/// The active chapter store. Rebuilt whenever the saved root changes —
/// `ref.invalidate(chapterStoreProvider)` after picking a folder.
final chapterStoreProvider = FutureProvider<ChapterStore>((ref) {
  return ref.watch(storageLocationServiceProvider).store();
});
