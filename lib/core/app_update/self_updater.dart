// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

import 'dart:io';

import 'package:app_self_update/app_self_update.dart';
import 'package:flutter/foundation.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../utils/logger.dart';
import 'release_keys.dart';

/// Waraq's updater on `app_self_update` (the same package and setup as
/// Tilawa): finds a newer release on GitHub with a file signed for this
/// device, downloads it with resume, checks its signature, size and
/// SHA-256, and installs it:
/// - Windows (installed by Waraq's setup, for this user): the setup runs
///   silently; Waraq quits and the setup reopens it.
/// - Android (the APK from GitHub, not Google Play): Android's own install
///   box opens. The first time, Android asks to allow installing apps
///   ([InstallPermissionNeeded]).
///
/// An install that can't replace itself (a build folder, a Play install)
/// opens the release page instead, with nothing downloaded.
///
/// Never installs by itself: [update] runs only when the person chose it.
class SelfUpdater {
  SelfUpdater({
    required Future<void> Function() quit,
    AndroidUpdateNotices? Function()? androidNotices,
    List<String>? publicKeys,
    @visibleForTesting AppSelfUpdate Function(String version)? create,
    @visibleForTesting Future<String> Function()? version,
  }) : _quit = quit,
       _androidNotices = androidNotices,
       _keys = publicKeys ?? trustedReleaseKeys(),
       _create = create,
       _version = version;

  final Future<void> Function() _quit;
  final AndroidUpdateNotices? Function()? _androidNotices;
  final List<String> _keys;
  final AppSelfUpdate Function(String version)? _create;
  final Future<String> Function()? _version;

  static const owner = 'kiritexs';
  static const repo = 'waraq';
  static const appId = 'waraq';

  /// Waraq's list of releases, for a link that works whatever the updater
  /// found: built from [owner] and [repo] only, never from release data.
  static final releasesPage = Uri.https('github.com', '/$owner/$repo/releases');

  /// The newest version the last [check] passed over because no trusted
  /// key verifies it (a wrong key in this build, or a tampered release),
  /// or null. Never offered, and its page never opened.
  String? get unverifiedVersion => _unverified;
  String? _unverified;

  Future<AppSelfUpdate?>? _updater;

  /// The running app's version, from the build ("0.1.0").
  Future<String> appVersion() async =>
      (_version ?? () async => (await PackageInfo.fromPlatform()).version)();

  /// Built once; null when no trusted key is valid (nothing is trusted, so
  /// nothing is offered).
  Future<AppSelfUpdate?> _get() => _updater ??= _build();

  Future<AppSelfUpdate?> _build() async {
    final version = await appVersion();
    if (_create case final create?) return create(version);
    if (_keys.isEmpty) {
      _log('updates are off: no trusted release key yet');
      return null;
    }
    try {
      return AppSelfUpdate.github(
        owner: owner,
        repo: repo,
        appId: appId,
        publicKeys: _keys,
        currentVersion: version,
        quit: _quit,
        // windows/installer/waraq.iss: /UPDATE reopens Waraq after a silent
        // install, unless /NORELAUNCH says not to.
        windowsSwitches: const ['/UPDATE'],
        windowsUnattendedSwitches: const ['/NORELAUNCH'],
        installer: !kIsWeb && Platform.isAndroid
            ? AndroidApkInstaller(notices: _androidNotices)
            : null,
        log: _log,
      );
    } on Object catch (e) {
      _log('updates are off: $e');
      return null;
    }
  }

  /// Once, early at start: whether the last update landed. Null when
  /// updates are off.
  Future<StartCheck?> confirmStart() async {
    final updater = await _get();
    if (updater == null) return null;
    final check = await updater.confirmStart();
    _log(switch (check) {
      StartInstalled(:final version) => 'start: $version installed',
      StartFailed(:final pending) =>
        'start: ${pending.version} not installed '
            '(${pending.attempts} attempts)',
      StartNothing() => 'start: no update pending',
    });
    return check;
  }

  /// The newest release to offer, or null: up to date, or nothing signed
  /// for this device. [skipped] is never offered. Throws [UpdateFailure]
  /// at [UpdateStage.check] when GitHub can't be read (offline, rate
  /// limited, an error answer), and [AppUpdatesOff] when no key is trusted:
  /// nothing could ever be installed, so it's never "up to date".
  Future<UpdateChoice?> check({String? skipped}) async {
    final updater = await _get();
    if (updater == null) throw const AppUpdatesOff();
    try {
      final choice = await updater.check(skipped: skipped);
      _unverified = updater.unverifiedVersion;
      if (_unverified case final v?) _log('passed over $v: not verified');
      return choice;
    } on UpdateFailure catch (e) {
      _log('check failed: $e');
      rethrow;
    }
  }

  /// Updates to [choice], once the person chose it. [byHand] hands the
  /// checked file to the person instead of installing it (after an install
  /// that didn't land twice). Throws [UpdateFailure], or
  /// [InstallPermissionNeeded] on Android before anything is downloaded.
  Future<InstallStart> update(
    UpdateChoice choice, {
    bool byHand = false,
    void Function(int got, int total)? onProgress,
  }) async {
    final updater = await _get();
    if (updater == null) {
      throw const UpdateFailure(UpdateStage.signature, 'no trusted key');
    }
    try {
      switch (await updater.readiness()) {
        case InstallUnsupported(:final reason):
          // An install this copy can't replace (a build folder, a Play
          // install): the release page, with nothing downloaded.
          _log('install unsupported ($reason): opening the release page');
          return await updater.openManually(choice);
        case InstallNeedsPermission():
          throw const InstallPermissionNeeded();
        case InstallReady():
          break;
      }
      final file = await updater.download(choice, onProgress: onProgress);
      if (byHand) return await updater.openManually(choice, file);
      return await updater.install(choice, file);
    } on UpdateFailure catch (e) {
      _log('failed at ${e.stage.name}: ${e.reason}');
      rethrow;
    }
  }

  /// Android: opens "Install unknown apps" for Waraq. False elsewhere, or
  /// when updates are off.
  Future<bool> openInstallSettings() async =>
      (await (await _get())?.openSettings()) ?? false;

  /// Keeps a download's bytes for next time; called while quitting.
  Future<void> cancel() async => (await _updater)?.cancel();

  /// Opens [releasesPage].
  Future<void> openReleasesPage() => openPage(releasesPage.toString());

  /// Opens [url] (a release page) in the default browser.
  Future<void> openPage(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  void _log(String message) => log.i('[app-update] $message');
}

/// No trusted release key is valid (`release_keys.dart`), so the updater
/// can't run.
class AppUpdatesOff implements Exception {
  const AppUpdatesOff();

  @override
  String toString() => 'updates are off: no trusted release key';
}

/// Android has to allow Waraq to install apps first ("Install unknown
/// apps"); [SelfUpdater.openInstallSettings] opens that page.
class InstallPermissionNeeded implements Exception {
  const InstallPermissionNeeded();

  @override
  String toString() => 'Android needs permission to install apps';
}
