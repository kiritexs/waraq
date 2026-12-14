// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// A library update the user started, owned by the app rather than by a
// screen.
//
// The update used to live in the Updates screen's State: leaving the tab
// orphaned its progress, coming back allowed a second one, and the
// Library tab could not start one at all. Here it is one app-wide
// notifier: any screen can start an update, every screen sees the same
// progress, and Cancel works from the app or from the notification.
//
// "Is one running?" is answered by the lease (`update_lease.dart`), not
// by this notifier — the background job runs in another engine and this
// one cannot see it. [start] therefore reports `alreadyRunning` for
// either.

import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/database_provider.dart';
import '../../../core/notifications/notification_service.dart';
import '../../../core/settings/app_settings_service.dart';
import '../../../core/utils/logger.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../downloads/data/download_service.dart';
import 'library_refresh_service.dart';
import 'library_update_foreground_service.dart';
import 'library_update_rules.dart';
import 'update_lease.dart';

/// What [LibraryUpdateController.start] did.
enum LibraryUpdateStart {
  started,

  /// One is running here or in the background job.
  alreadyRunning,

  /// Downloaded-only mode is on: the user asked the app not to reach the
  /// network, and an update is nothing but network.
  downloadedOnly,
}

/// How a finished update went — what a screen tells the user when no
/// notification did.
class LibraryUpdateOutcome {
  const LibraryUpdateOutcome({
    required this.failed,
    required this.cancelled,
    required this.crashed,
    required this.announced,
    this.checked = 0,
    this.skipped = 0,
  });

  /// Novels that could not be checked.
  final int failed;

  final bool cancelled;

  /// The update itself threw (not one novel — the whole run).
  final bool crashed;

  /// It already told the user by notification (they were not looking).
  final bool announced;

  /// Novels it set out to check, and novels smart update left alone.
  final int checked;
  final int skipped;

  /// Smart update skipped every novel: the update did nothing at all,
  /// and without a word the user sees a refresh that "doesn't work".
  bool get allSkipped => checked == 0 && skipped > 0;

  /// Whether the app should say something on screen.
  bool get worthTelling =>
      !announced && !cancelled && (crashed || failed > 0 || allSkipped);

  @override
  bool operator ==(Object other) =>
      other is LibraryUpdateOutcome &&
      other.failed == failed &&
      other.cancelled == cancelled &&
      other.crashed == crashed &&
      other.announced == announced &&
      other.checked == checked &&
      other.skipped == skipped;

  @override
  int get hashCode =>
      Object.hash(failed, cancelled, crashed, announced, checked, skipped);
}

/// The update this app is running, if any — or how the last one ended.
class LibraryUpdateState {
  const LibraryUpdateState.idle({this.lastOutcome})
    : progress = null,
      categoryId = null,
      cancelling = false;

  const LibraryUpdateState.running(
    LibraryUpdateProgress this.progress, {
    this.categoryId,
    this.cancelling = false,
  }) : lastOutcome = null;

  final LibraryUpdateProgress? progress;

  /// The library tab being updated, or null for the whole library / an
  /// explicit list.
  final int? categoryId;

  /// Cancel was asked for; the update stops before its next novel.
  final bool cancelling;

  /// How the previous update ended; null while running or before any.
  final LibraryUpdateOutcome? lastOutcome;

  bool get isRunning => progress != null;

  LibraryUpdateState withProgress(LibraryUpdateProgress progress) =>
      LibraryUpdateState.running(
        progress,
        categoryId: categoryId,
        cancelling: cancelling,
      );

  @override
  bool operator ==(Object other) =>
      other is LibraryUpdateState &&
      other.progress == progress &&
      other.categoryId == categoryId &&
      other.cancelling == cancelling &&
      other.lastOutcome == lastOutcome;

  @override
  int get hashCode =>
      Object.hash(progress, categoryId, cancelling, lastOutcome);
}

/// Swappable in tests — every call crosses to native.
final libraryUpdateForegroundServiceProvider =
    Provider<LibraryUpdateForegroundService>(
      (ref) => const LibraryUpdateForegroundService(),
    );

/// Whether the user is looking at the app right now. A finished update
/// announces itself only when they are not.
final appInForegroundProvider = Provider<bool Function()>(
  (ref) =>
      () => WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed,
);

class LibraryUpdateController extends Notifier<LibraryUpdateState> {
  /// The run in progress: its service and its stop signal.
  LibraryRefreshService? _service;
  UpdateCancelToken? _token;

  /// Bumped by every start, so only the run that owns the state may
  /// change it — a start refused late (another engine won the lease) must
  /// not reset the state of the run that is going.
  int _generation = 0;

  DateTime _lastShown = DateTime.fromMillisecondsSinceEpoch(0);

  /// Mihon's notification throttle: one post per 500 ms, final excepted.
  static const Duration _notificationThrottle = Duration(milliseconds: 500);

  static const LibraryUpdateProgress _starting = LibraryUpdateProgress(
    done: 0,
    total: 0,
    current: [],
  );

  @override
  LibraryUpdateState build() {
    final foreground = ref.read(libraryUpdateForegroundServiceProvider);
    foreground.onCancel(cancel);
    ref.onDispose(() => foreground.onCancel(null));
    return const LibraryUpdateState.idle();
  }

  /// Starts [request] and returns as soon as it is under way — the update
  /// itself carries on in the background of the app.
  Future<LibraryUpdateStart> start(LibraryUpdateRequest request) async {
    // Claimed SYNCHRONOUSLY, before the first await: a second tap (or a
    // pull right after a tap) must see a running update, not a gap.
    if (state.isRunning) return LibraryUpdateStart.alreadyRunning;
    final generation = ++_generation;
    final token = UpdateCancelToken();
    _token = token;
    state = LibraryUpdateState.running(
      _starting,
      categoryId: request.categoryId,
    );

    bool mine() => generation == _generation;
    void release({LibraryUpdateOutcome? outcome}) {
      if (!mine()) return;
      _token = null;
      _service = null;
      state = LibraryUpdateState.idle(lastOutcome: outcome);
    }

    final LibraryRefreshService service;
    final AppLocalizations strings;
    try {
      final settings = ref.read(appSettingsServiceProvider);
      if (await settings.getDownloadedOnlyMode()) {
        release();
        return LibraryUpdateStart.downloadedOnly;
      }
      // A cheap early answer for the common case; the run's own acquire
      // is the authority, and a lost race is settled below.
      if (await UpdateLease.isHeld(ref.read(databaseProvider))) {
        release();
        return LibraryUpdateStart.alreadyRunning;
      }
      service = await ref.read(libraryRefreshServiceProvider.future);
      strings = lookupAppLocalizations(
        await resolveNotificationLocale(settings),
      );
    } catch (e) {
      // Nothing started; the caller shows the failure.
      release();
      rethrow;
    }
    _service = service;

    // Completes when the update has really begun (its first progress) or
    // was refused — so a caller never says "updating" for an update that
    // lost the lease to another engine.
    final begun = Completer<LibraryUpdateStart>();
    unawaited(
      _run(service, request, token, strings, begun, mine, release).catchError((
        Object e,
        StackTrace st,
      ) {
        log.e('[updates] update failed', error: e, stackTrace: st);
        release(
          outcome: const LibraryUpdateOutcome(
            failed: 0,
            cancelled: false,
            crashed: true,
            announced: false,
          ),
        );
        if (!begun.isCompleted) begun.completeError(e, st);
      }),
    );
    return begun.future;
  }

  /// Stops the running update before its next novel — this app's, or the
  /// background job's through the lease.
  Future<void> cancel() async {
    final token = _token;
    if (token != null) {
      token.cancel();
      // `_service.cancel()` is the same token; set here too in case the
      // run is already past its start.
      _service?.cancel();
      if (state.isRunning) {
        state = LibraryUpdateState.running(
          state.progress!,
          categoryId: state.categoryId,
          cancelling: true,
        );
      }
    }
    try {
      await UpdateLease.requestCancel(ref.read(databaseProvider));
    } catch (e) {
      log.w('[updates] cancel request failed: $e');
    }
  }

  Future<void> _run(
    LibraryRefreshService service,
    LibraryUpdateRequest request,
    UpdateCancelToken token,
    AppLocalizations t,
    Completer<LibraryUpdateStart> begun,
    bool Function() mine,
    void Function({LibraryUpdateOutcome? outcome}) release,
  ) async {
    final foreground = ref.read(libraryUpdateForegroundServiceProvider);
    final inForeground = ref.read(appInForegroundProvider);
    var shown = false;
    var announced = false;
    LibraryUpdateOutcome? outcome;
    try {
      final result = await service.run(
        request,
        cancelToken: token,
        announce: () => announced = !inForeground(),
        onProgress: (p) {
          if (!begun.isCompleted) begun.complete(LibraryUpdateStart.started);
          if (!mine()) return;
          state = state.withProgress(p);
          // Nothing to check: no notification to flash up and down.
          if (p.total == 0) return;
          final now = DateTime.now();
          final last = p.done == p.total;
          if (!last && now.difference(_lastShown) < _notificationThrottle) {
            return;
          }
          _lastShown = now;
          shown = true;
          unawaited(
            foreground.show(
              title: t.libraryUpdateProgressTitle(p.done, p.total),
              text: p.current.join('\n'),
              done: p.done,
              total: p.total,
              cancelLabel: t.commonCancel,
              channelName: t.notificationChannelProgress,
            ),
          );
        },
      );
      if (!begun.isCompleted) {
        begun.complete(
          result.alreadyRunning
              ? LibraryUpdateStart.alreadyRunning
              : LibraryUpdateStart.started,
        );
      }
      if (!result.alreadyRunning) {
        outcome = LibraryUpdateOutcome(
          failed: result.failed,
          cancelled: result.cancelled,
          crashed: false,
          announced: announced,
          checked: result.checked,
          skipped: result.skipped,
        );
        if (!result.cancelled) await _startQueuedDownloads();
      }
    } finally {
      if (shown) await foreground.stop();
    }
    release(outcome: outcome);
  }

  /// New chapters the update queued are rows only; start them.
  Future<void> _startQueuedDownloads() async {
    try {
      if (!await ref.read(appSettingsServiceProvider).getDownloadNewChapters()) {
        return;
      }
      await (await ref.read(downloadServiceProvider.future)).resumeQueue();
    } catch (e) {
      log.w('[updates] could not start new-chapter downloads: $e');
    }
  }
}

final libraryUpdateControllerProvider =
    NotifierProvider<LibraryUpdateController, LibraryUpdateState>(
      LibraryUpdateController.new,
    );
