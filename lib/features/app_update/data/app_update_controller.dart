// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// New versions of Waraq itself (not new chapters — that is
// `features/updates/`). Ported from Tilawa's update controller: the same
// package, the same states, the same rules.

import 'dart:io';

import 'package:app_self_update/app_self_update.dart' as su;
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show Locale;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/app_update/app_update_rules.dart';
import '../../../core/app_update/self_updater.dart';
import '../../../core/database/database_provider.dart';
import '../../../core/settings/app_settings_service.dart';
import '../../../core/window/desktop_window.dart';
import '../../../l10n/generated/app_localizations.dart';

enum AppUpdateStage { idle, checking, upToDate, available, downloading, failed }

/// Why the last check or update didn't work, for the message.
enum AppUpdateProblem {
  offline,
  unverified,
  cantVerify,
  notInstalled,
  needsPermission,
  off,
  other,
}

/// A release on offer.
@immutable
class AppRelease {
  const AppRelease({required this.version, this.pageUrl = '', this.notes = ''});

  final String version;
  final String pageUrl;
  final String notes;

  @override
  bool operator ==(Object other) =>
      other is AppRelease &&
      other.version == version &&
      other.pageUrl == pageUrl &&
      other.notes == notes;

  @override
  int get hashCode => Object.hash(version, pageUrl, notes);
}

/// What the updater knows. Nothing here ever installs by itself: the person
/// picks Update, Later or Skip.
@immutable
class AppUpdateState {
  const AppUpdateState({
    this.stage = AppUpdateStage.idle,
    this.current = '',
    this.release,
    this.progress,
    this.problem,
    this.dismissed = false,
  });

  final AppUpdateStage stage;

  /// The running app's version, once known.
  final String current;

  /// The release on offer, newer than [current] and not skipped.
  final AppRelease? release;

  /// 0..1 while downloading; null when the size isn't known.
  final double? progress;
  final AppUpdateProblem? problem;

  /// "Later" was chosen: the offer hides until the next check.
  final bool dismissed;

  /// Whether the offer shows.
  bool get offer => release != null && !dismissed;

  AppUpdateState copyWith({
    AppUpdateStage? stage,
    double? progress,
    AppUpdateProblem? problem,
    bool clearProblem = false,
    bool? dismissed,
  }) => AppUpdateState(
    stage: stage ?? this.stage,
    current: current,
    release: release,
    progress: progress ?? this.progress,
    problem: clearProblem ? null : (problem ?? this.problem),
    dismissed: dismissed ?? this.dismissed,
  );
}

/// The one updater. Waraq quits through it on Windows (the setup reopens
/// it); Android's install box ends the app itself.
final selfUpdaterProvider = Provider<SelfUpdater>((ref) {
  late final SelfUpdater updater;
  updater = SelfUpdater(
    // Windows: the setup has started and waits for Waraq to quit. Waraq's
    // own shutdown, never `exit()` (app_self_update's README): each step
    // at most two seconds, so a slow one can't keep the setup waiting.
    quit: () async {
      await _bounded(updater.cancel);
      await _bounded(() => ref.read(databaseProvider).close());
      if (kIsWeb || !Platform.isWindows) return;
      // The way the title bar's close button quits (the runner ends the
      // process when the window closes). No window yet: nothing else holds
      // Waraq up, so end it.
      final window = appWindow;
      if (window != null) {
        window.close();
      } else {
        exit(0);
      }
    },
    androidNotices: () {
      final locale =
          ref.read(appLocaleProvider).valueOrNull ??
          PlatformDispatcher.instance.locale;
      final t = lookupAppLocalizations(
        AppLocalizations.supportedLocales.any(
              (l) => l.languageCode == locale.languageCode,
            )
            ? Locale(locale.languageCode)
            : const Locale('en'),
      );
      return su.AndroidUpdateNotices(
        channelName: t.appUpdateChannel,
        readyTitle: t.appUpdateReadyTitle,
        readyText: t.appUpdateReadyText,
        updatedTitle: t.appUpdateUpdatedTitle,
      );
    },
  );
  return updater;
});

/// One shutdown step: at most two seconds, and a failure doesn't stop the
/// ones after it.
Future<void> _bounded(Future<void> Function() step) async {
  try {
    await step().timeout(const Duration(seconds: 2));
  } on Object {
    // Quitting matters more than this step.
  }
}

final appUpdateProvider = NotifierProvider<AppUpdateController, AppUpdateState>(
  AppUpdateController.new,
);

/// Whether Waraq looks for a new version by itself (on by default).
final appUpdateAutoCheckProvider = StreamProvider<bool>(
  (ref) => ref.watch(appSettingsServiceProvider).watchAppUpdateAutoCheck(),
);

class AppUpdateController extends Notifier<AppUpdateState> {
  /// The release and file on offer, as the package picked them.
  su.UpdateChoice? _choice;

  /// An update that was started but didn't land (SmartScreen, say), and
  /// how many times: after two, Update hands the file over instead.
  String? _failedVersion;
  int _failedAttempts = 0;

  @override
  AppUpdateState build() => const AppUpdateState();

  SelfUpdater get _updater => ref.read(selfUpdaterProvider);
  AppSettingsService get _settings => ref.read(appSettingsServiceProvider);

  /// Once, early at start: did the last update land? One that didn't is
  /// said on its offer at the next check.
  Future<void> confirmStart() async {
    try {
      final check = await _updater.confirmStart();
      if (check is su.StartFailed) {
        _failedVersion = check.pending.version;
        _failedAttempts = check.pending.attempts;
      }
    } on Object {
      // Nothing to report: the next update simply starts afresh.
    }
  }

  /// The check on its own (at start, then hourly while open): only when
  /// switched on and due, and silent when it fails.
  Future<void> checkIfDue() async {
    if (!await _settings.getAppUpdateAutoCheck()) return;
    final last = await _settings.getAppUpdateLastCheck();
    if (!appUpdateCheckDue(DateTime.now(), last)) return;
    await check();
  }

  /// Looks for a newer release. [manual] (About → Check for updates) also
  /// offers a version the person skipped, and reports failures; the daily
  /// check on its own stays silent.
  Future<void> check({bool manual = false}) async {
    if (state.stage == AppUpdateStage.downloading) return;
    if (_inFlight case final running?) {
      // A check on its own is running: Check now waits for it, then looks
      // again so its own answer (or failure) is the one shown.
      if (!manual) return;
      await running;
    }
    final done = _check(manual: manual);
    _inFlight = done;
    try {
      await done;
    } finally {
      if (identical(_inFlight, done)) _inFlight = null;
    }
  }

  Future<void>? _inFlight;

  Future<void> _check({required bool manual}) async {
    final before = state;
    // The offer stays while it looks again, so the toast for it isn't
    // said twice (app.dart says it when a NEW version appears).
    state = state.copyWith(stage: AppUpdateStage.checking, clearProblem: true);
    try {
      final current = state.current.isNotEmpty
          ? state.current
          : await _updater.appVersion();
      final skipped = manual ? '' : await _settings.getAppUpdateSkipped();
      final choice = await _updater.check(
        skipped: skipped.isEmpty ? null : skipped,
      );
      await _settings.setAppUpdateLastCheck(
        DateTime.now().millisecondsSinceEpoch,
      );
      // A newer release no trusted key verifies: said after Check now
      // only, never as an offer, and never offered or linked to.
      if (choice == null && _updater.unverifiedVersion != null) {
        _choice = null;
        state = manual
            ? AppUpdateState(
                stage: AppUpdateStage.failed,
                current: current,
                problem: AppUpdateProblem.cantVerify,
              )
            : before;
        return;
      }
      _choice = choice;
      final release = choice == null
          ? null
          : AppRelease(
              version: choice.release.version,
              pageUrl: choice.release.page?.toString() ?? '',
              notes: choice.release.notes ?? '',
            );
      state = AppUpdateState(
        stage: release != null
            ? AppUpdateStage.available
            : AppUpdateStage.upToDate,
        current: current,
        release: release,
        problem: release != null && release.version == _failedVersion
            ? AppUpdateProblem.notInstalled
            : null,
      );
    } on Object catch (e) {
      // The check on its own fails silently: whatever showed before stays.
      state = manual
          ? AppUpdateState(
              stage: AppUpdateStage.failed,
              current: state.current,
              problem: problemOf(e),
            )
          : before;
    }
  }

  /// Hides the offer until the next check.
  void later() => state = state.copyWith(dismissed: true);

  /// Never offers this version again; a newer one is still offered.
  Future<void> skip() async {
    final release = state.release;
    if (release == null) return;
    await _settings.setAppUpdateSkipped(release.version);
    _choice = null;
    state = AppUpdateState(current: state.current);
  }

  /// Opens Waraq's list of releases, whatever the last check found.
  Future<void> openReleasesPage() => _updater.openReleasesPage();

  /// Opens the release's page (its notes and every download).
  Future<void> openReleasePage() async {
    final url = state.release?.pageUrl ?? '';
    if (url.isNotEmpty) await _updater.openPage(url);
  }

  /// Android: opens "Install unknown apps" for Waraq. The message goes, so
  /// the next tap on the row is Update again.
  Future<void> openInstallSettings() async {
    await _updater.openInstallSettings();
    state = state.copyWith(stage: AppUpdateStage.available, clearProblem: true);
  }

  /// The person chose to update. On Windows Waraq quits here and its setup
  /// reopens it; on Android, Android's install box opens.
  Future<void> update() async {
    final choice = _choice;
    if (choice == null ||
        state.stage == AppUpdateStage.downloading ||
        state.stage == AppUpdateStage.checking) {
      return;
    }
    state = state.copyWith(
      stage: AppUpdateStage.downloading,
      progress: 0,
      clearProblem: true,
    );
    var shown = 0.0;
    try {
      await _updater.update(
        choice,
        // Desktop only: Android has no "open the file by hand" (its own
        // install box already is that).
        byHand:
            !Platform.isAndroid &&
            choice.release.version == _failedVersion &&
            _failedAttempts >= 2,
        onProgress: (got, total) {
          if (total <= 0) return;
          final p = (got / total).clamp(0.0, 1.0);
          // Whole percents: a 30 MB file arrives in hundreds of chunks.
          if (p - shown >= 0.01 || p == 1) {
            shown = p;
            state = state.copyWith(progress: p);
          }
        },
      );
      state = state.copyWith(stage: AppUpdateStage.available);
    } on su.UpdateFailure catch (e) {
      state = e.stage == su.UpdateStage.cancelled
          ? state.copyWith(stage: AppUpdateStage.available)
          : state.copyWith(stage: AppUpdateStage.failed, problem: problemOf(e));
    } on Object catch (e) {
      state = state.copyWith(
        stage: AppUpdateStage.failed,
        problem: problemOf(e),
      );
    }
  }

  /// The message for a failure.
  @visibleForTesting
  static AppUpdateProblem problemOf(Object e) => switch (e) {
    AppUpdatesOff() => AppUpdateProblem.off,
    InstallPermissionNeeded() => AppUpdateProblem.needsPermission,
    // No answer from GitHub (offline, a timeout, a page that isn't
    // GitHub's). A rate limit or an error answer reached GitHub: the
    // general message.
    su.UpdateFailure(
      stage: su.UpdateStage.check,
      httpStatus: null,
      retryAt: null,
    ) =>
      AppUpdateProblem.offline,
    su.UpdateFailure(
      stage: su.UpdateStage.signature ||
          su.UpdateStage.size ||
          su.UpdateStage.sha256,
    ) =>
      AppUpdateProblem.unverified,
    su.UpdateFailure(stage: su.UpdateStage.download) =>
      AppUpdateProblem.offline,
    _ => AppUpdateProblem.other,
  };
}
