// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Where the in-app browser keeps its data on Windows, and how it is wiped.
//
// WebView2 keeps a whole browser profile — cookies, cache, site storage,
// service workers — in a "user data folder". Named by nobody, it is
// `<exe>.WebView2` NEXT TO THE EXE: 46 MB beside waraq.exe on the dev PC,
// emptied by no button, and — worse — unwritable when the installer puts
// Waraq in Program Files (an all-users install), where every in-app
// browser then failed to start.
//
// So the app names one: `WebView2` inside its own machine-local data
// folder (`%LOCALAPPDATA%\…`, beside the library database), through ONE
// shared environment handed to every browser and cookie call
// ([webViewEnvironment]). WebView2 needs every browser on a folder to use
// the same options; a call without the environment silently starts a
// second one at the default folder — the hidden browser whose cookie
// reads came back empty on Windows (2026-12-14).
//
// Wiping: the plugin cannot clear "everything" on Windows, so the folder
// itself is deleted. That only works once WebView2 lets go of it, which can
// take a few seconds after the last browser closes; if it still holds on,
// a marker file asks for the delete at the next start, before any browser
// opens.
//
// Elsewhere (Android, iOS, macOS) the system keeps the browser's data in
// the app's private storage, and none of this applies.

import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:path/path.dart' as p;

import '../../../core/storage/app_internal_storage.dart';
import '../../../core/utils/logger.dart';

/// The profile folder's name inside the app's data folder.
const String kWebViewProfileDirName = 'WebView2';

/// Marker asking for the profile to be deleted at the next start.
const String kWebViewProfileDeleteMarker = 'WebView2.delete-pending';

/// Whether this platform gets an app-chosen profile folder.
bool get usesWebViewProfile =>
    !kIsWeb && defaultTargetPlatform == TargetPlatform.windows;

Future<WebViewEnvironment?>? _environment;

/// The one environment every in-app browser and cookie call uses; null
/// where the platform picks the folder itself. Created on first use, after
/// [cleanUpWebViewProfiles].
///
/// A failed start is not kept: the next call tries again (a folder locked
/// for a moment must not break every browser until the app restarts). A
/// call made while [wipeWebViewProfile] is deleting the folder waits for it.
Future<WebViewEnvironment?> webViewEnvironment() =>
    _environment ??= _startEnvironment();

/// Set while [wipeWebViewProfile] runs; a new environment waits for it.
Future<void>? _wiping;

/// Tests replace how the environment is made (the real one needs WebView2).
@visibleForTesting
Future<WebViewEnvironment?> Function()? debugCreateWebViewEnvironment;

/// Tests start from no environment.
@visibleForTesting
void debugResetWebViewEnvironment() {
  _environment = null;
  _wiping = null;
}

Future<WebViewEnvironment?> _startEnvironment() async {
  final wiping = _wiping;
  if (wiping != null) await wiping;
  try {
    return await (debugCreateWebViewEnvironment ?? _createEnvironment)();
  } catch (e) {
    log.w('[webview] starting the browser profile failed: $e');
    _environment = null;
    rethrow;
  }
}

Future<WebViewEnvironment?> _createEnvironment() async {
  if (!usesWebViewProfile) return null;
  final root = Directory(await appInternalPath(''));
  await cleanUpWebViewProfiles(
    appDataRoot: root,
    executable: Platform.resolvedExecutable,
  );
  final folder = Directory(p.join(root.path, kWebViewProfileDirName));
  await folder.create(recursive: true);
  return WebViewEnvironment.create(
    settings: WebViewEnvironmentSettings(userDataFolder: folder.path),
  );
}

/// Before any browser opens: deletes the profile WebView2 used to keep next
/// to the exe, and a profile a clear could not finish deleting.
///
/// Best effort — a folder that will not go is left for the next start
/// (the marker stays) rather than failing the browser that asked.
@visibleForTesting
Future<void> cleanUpWebViewProfiles({
  required Directory appDataRoot,
  required String executable,
}) async {
  final old = Directory('$executable.WebView2');
  if (await old.exists()) {
    try {
      await old.delete(recursive: true);
    } catch (e) {
      log.w('[webview] could not delete the old profile next to the exe: $e');
    }
  }
  final marker = File(p.join(appDataRoot.path, kWebViewProfileDeleteMarker));
  if (await marker.exists()) {
    final profile = Directory(p.join(appDataRoot.path, kWebViewProfileDirName));
    if (await _deleteFolder(profile, attempts: 1)) {
      await marker.delete();
    }
  }
}

/// How a wipe went.
enum WebViewProfileWipe {
  /// Gone now.
  done,

  /// Still in use; it goes at the next start.
  atNextStart,
}

/// Deletes the whole profile — every site's cookies, cache and storage.
/// Closes the shared environment first; the caller makes sure no in-app
/// browser is open (Settings is a different screen).
Future<WebViewProfileWipe> wipeWebViewProfile({
  Duration retryFor = const Duration(seconds: 5),
}) async {
  final done = Completer<void>();
  final previous = _environment;
  _environment = null;
  _wiping = done.future;
  try {
    WebViewEnvironment? env;
    try {
      env = await previous;
    } catch (_) {
      // It never started; there is nothing to close.
    }
    try {
      await env?.dispose();
    } catch (e) {
      log.w('[webview] closing the environment: $e');
    }
    final root = Directory(await appInternalPath(''));
    return await wipeWebViewProfileIn(root, retryFor: retryFor);
  } finally {
    _wiping = null;
    done.complete();
  }
}

/// [wipeWebViewProfile] for an explicit [appDataRoot] — testable.
@visibleForTesting
Future<WebViewProfileWipe> wipeWebViewProfileIn(
  Directory appDataRoot, {
  Duration retryFor = const Duration(seconds: 5),
}) async {
  final profile = Directory(p.join(appDataRoot.path, kWebViewProfileDirName));
  // WebView2's processes can outlive the last browser by a few seconds.
  final attempts = (retryFor.inMilliseconds ~/ 500).clamp(1, 100);
  if (await _deleteFolder(profile, attempts: attempts)) {
    return WebViewProfileWipe.done;
  }
  await File(
    p.join(appDataRoot.path, kWebViewProfileDeleteMarker),
  ).writeAsString('pending');
  return WebViewProfileWipe.atNextStart;
}

/// Size of the profile in bytes, or null where there is none to show.
Future<int?> webViewProfileSize() async {
  if (!usesWebViewProfile) return null;
  final dir = Directory(
    p.join(await appInternalPath(''), kWebViewProfileDirName),
  );
  return folderSize(dir);
}

/// Bytes under [dir]; 0 when it does not exist. Unreadable entries count
/// as nothing.
@visibleForTesting
Future<int> folderSize(Directory dir) async {
  if (!await dir.exists()) return 0;
  var total = 0;
  try {
    await for (final e in dir.list(recursive: true, followLinks: false)) {
      if (e is File) {
        try {
          total += await e.length();
        } catch (_) {}
      }
    }
  } catch (_) {}
  return total;
}

Future<bool> _deleteFolder(Directory dir, {required int attempts}) async {
  for (var i = 0; i < attempts; i++) {
    if (!await dir.exists()) return true;
    try {
      await dir.delete(recursive: true);
      return true;
    } catch (e) {
      if (i == attempts - 1) {
        log.w('[webview] profile still in use: $e');
        return false;
      }
      await Future<void>.delayed(const Duration(milliseconds: 500));
    }
  }
  return !await dir.exists();
}
