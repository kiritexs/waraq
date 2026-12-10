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

/// The update this app is running, if any.
class LibraryUpdateState {
  const LibraryUpdateState.idle()
    : progress = null,
      categoryId = null,
      cancelling = false;

  const LibraryUpdateState.running(
    LibraryUpdateProgress this.progress, {
    this.categoryId,
    this.cancelling = false,
  });

  final LibraryUpdateProgress? progress;

  /// The library tab being updated, or null for the whole library / an
  /// explicit list.
  final int? categoryId;

  /// Cancel was asked for; the update stops before its next novel.
  final bool cancelling;

  bool get isRunning => progress != null;

  @override
  bool operator ==(Object other) =>
      other is LibraryUpdateState &&
      other.progress == progress &&
      other.categoryId == categoryId &&
      other.cancelling == cancelling;

  @override
  int get hashCode => Object.hash(progress, categoryId, cancelling);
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
  LibraryRefreshService? _running;
  DateTime _lastShown = DateTime.fromMillisecondsSinceEpoch(0);

  /// Mihon's notification throttle: one post per 500 ms, final excepted.
  static const Duration _notificationThrottle = Duration(milliseconds: 500);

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
    if (state.isRunning) return LibraryUpdateStart.alreadyRunning;
    final settings = ref.read(appSettingsServiceProvider);
    if (await settings.getDownloadedOnlyMode()) {
      return LibraryUpdateStart.downloadedOnly;
    }
    final db = ref.read(databaseProvider);
    // A cheap early answer for the common case. The run's own acquire is
    // the authority; a race between here and there is settled below.
    if (await UpdateLease.isHeld(db)) return LibraryUpdateStart.alreadyRunning;

    // Throws to the caller, which shows it: nothing has started yet.
    final service = await ref.read(libraryRefreshServiceProvider.future);
    final strings = lookupAppLocalizations(
      await resolveNotificationLocale(settings),
    );

    state = LibraryUpdateState.running(
      const LibraryUpdateProgress(done: 0, total: 0, current: []),
      categoryId: request.categoryId,
    );
    _running = service;
    // Completes when the update has really begun (its first progress) or
    // was refused — so a caller never says "updating" for an update that
    // lost the race for the lease to another engine.
    final begun = Completer<LibraryUpdateStart>();
    unawaited(
      _run(service, request, strings, begun).catchError((
        Object e,
        StackTrace st,
      ) {
        log.e('[updates] update failed', error: e, stackTrace: st);
        if (!begun.isCompleted) begun.completeError(e, st);
      }),
    );
    return begun.future;
  }

  /// Stops the running update before its next novel — this app's, or the
  /// background job's through the lease.
  Future<void> cancel() async {
    final running = _running;
    if (running != null) {
      running.cancel();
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
    AppLocalizations t,
    Completer<LibraryUpdateStart> begun,
  ) async {
    final foreground = ref.read(libraryUpdateForegroundServiceProvider);
    final inForeground = ref.read(appInForegroundProvider);
    var shown = false;
    try {
      final result = await service.run(
        request,
        announce: () => !inForeground(),
        onProgress: (p) {
          if (!begun.isCompleted) begun.complete(LibraryUpdateStart.started);
          state = LibraryUpdateState.running(
            p,
            categoryId: state.categoryId,
            cancelling: state.cancelling,
          );
          final now = DateTime.now();
          final last = p.done == p.total && p.total > 0;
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
      if (!result.cancelled && !result.alreadyRunning) {
        await _startQueuedDownloads();
      }
    } finally {
      _running = null;
      state = const LibraryUpdateState.idle();
      if (shown) await foreground.stop();
    }
  }

  /// New chapters the update queued are rows only; start them.
  Future<void> _startQueuedDownloads() async {
    try {
      if (!await ref
          .read(appSettingsServiceProvider)
          .getDownloadNewChapters()) {
        return;
      }
      (await ref.read(downloadServiceProvider.future)).resumeQueue();
    } catch (e) {
      log.w('[updates] could not start new-chapter downloads: $e');
    }
  }
}

final libraryUpdateControllerProvider =
    NotifierProvider<LibraryUpdateController, LibraryUpdateState>(
      LibraryUpdateController.new,
    );
