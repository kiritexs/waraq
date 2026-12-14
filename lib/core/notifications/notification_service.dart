// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// System notifications.
//
// CHANNELS, AND WHY THERE ARE THREE
// ---------------------------------
// Mihon splits its notifications into channel groups — library,
// downloader, new chapters — and the reason is not tidiness: on Android
// a channel is the unit the USER silences. One channel for everything
// means someone who does not want a running-progress bar in their
// shade has to turn off the "new chapters" notification they actually
// wanted. Three channels, split by what a person would plausibly want
// to mute independently:
//
//   newChapters   the payoff — "3 new chapters in Novel X"
//   progress      the running library sweep; low importance, silent
//   downloads     download finished / failed
//
// WHY IT IS AN INTERFACE
// ----------------------
// `flutter_local_notifications` needs a platform binding, so any code
// that touches it directly cannot be unit-tested. Everything in the app
// depends on this abstract class instead; the real implementation is
// the only thing that knows the plugin exists, and tests use a fake
// that records calls.

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show Locale, basicLocaleListResolution;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/generated/app_localizations.dart';
import '../database/database_provider.dart';
import '../settings/app_settings_service.dart';
import '../utils/logger.dart';

/// Stable ids. Reusing an id REPLACES the notification rather than
/// stacking a second one, which is what makes the progress bar update
/// in place instead of spamming the shade.
class NotificationIds {
  NotificationIds._();

  static const int librarySweepProgress = -101;
  static const int librarySweepError = -102;

  /// The in-app update's foreground-service notification
  /// (`LibraryUpdateService.kt`) — its own id, apart from the background
  /// job's [librarySweepProgress], so neither can replace the other.
  static const int libraryUpdateService = -104;

  /// Summary that groups the per-novel new-chapter notifications.
  static const int newChaptersSummary = -301;

  /// Per-novel notifications start here and add the novel id, so a
  /// second sweep updates a novel's own notification rather than
  /// adding another.
  static const int newChaptersBase = 100000;

  static const int downloadProgress = -201;
  static const int downloadComplete = -202;
}

class NotificationChannels {
  NotificationChannels._();

  static const String newChapters = 'new_chapters';
  static const String progress = 'library_progress';
  static const String downloads = 'downloads';

  /// Android group key — per-novel notifications collapse under one
  /// summary rather than filling the shade with a row per novel.
  static const String newChaptersGroup = 'app.waraq.reader.NEW_CHAPTERS';
}

/// What a tapped notification should open.
typedef NotificationTap = void Function(String? payload);

abstract class NotificationService {
  /// Creates channels and wires the tap handler. Safe to call twice.
  Future<void> init({NotificationTap? onTap});

  /// True when the OS will actually show what we post. False both when
  /// the user declined and when nothing has been asked yet — callers
  /// that care about the difference should call [request].
  Future<bool> isPermitted();

  /// Asks the OS. Returns whether it ended up granted. On Android 12
  /// and below there is nothing to ask, so this is true.
  Future<bool> request();

  Future<void> showNewChapters({
    required int novelId,
    required String novelTitle,
    required List<String> chapterNames,
    required int totalNew,
  });

  /// Posts the summary that the per-novel entries group under.
  Future<void> showNewChaptersSummary({
    required int novelCount,
    required int chapterCount,
  });

  Future<void> showSweepProgress({
    required String novelTitle,
    required int current,
    required int total,
  });

  Future<void> showSweepFailed({required int failedCount});

  /// In-place progress while a download run is working.
  Future<void> showDownloadProgress({
    required String chapterName,
    required int current,
    required int total,
  });

  Future<void> showDownloadsComplete({
    required int completed,
    required int failed,
  });

  Future<void> cancel(int id);

  Future<void> cancelAll();
}

/// The language notifications are written in.
///
/// The user's in-app choice, else the system's preferences, resolved
/// against what the app ships exactly the way `MaterialApp` resolves it,
/// so the notification shade and the app never disagree. Read from the
/// settings table rather than the widget tree because the background
/// update job posts with no widget tree at all.
Future<Locale> resolveNotificationLocale(AppSettingsService settings) async {
  Locale? chosen;
  try {
    chosen = await settings.getLocale();
  } catch (_) {
    // Fall through to the system's languages.
  }
  return basicLocaleListResolution(
    chosen != null ? [chosen] : PlatformDispatcher.instance.locales,
    AppLocalizations.supportedLocales,
  );
}

/// How many chapter names a per-novel notification lists before it
/// summarises. Mihon's number, and for the same reason: past a handful
/// the list stops being readable at a glance and the count carries more
/// than the names do.
const int kMaxListedChapters = 5;

class LocalNotificationService implements NotificationService {
  LocalNotificationService({
    FlutterLocalNotificationsPlugin? plugin,
    Future<Locale> Function()? locale,
  }) : _plugin = plugin ?? FlutterLocalNotificationsPlugin(),
       _locale =
           locale ??
           (() async => basicLocaleListResolution(
             PlatformDispatcher.instance.locales,
             AppLocalizations.supportedLocales,
           ));

  final FlutterLocalNotificationsPlugin _plugin;
  final Future<Locale> Function() _locale;
  bool _ready = false;

  /// The language the channels were last created in. See [_strings].
  Locale? _channelsLocale;

  /// Held so two callers that both `init()` before either finishes wait
  /// on the SAME initialization rather than each running one. The
  /// onboarding step and the background worker can both reach this, and
  /// a second `initialize` on the same plugin instance is not something
  /// to find out about in the field.
  Future<void>? _initializing;

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  @override
  Future<void> init({NotificationTap? onTap}) {
    if (_ready) return Future<void>.value();
    return _initializing ??= _init(onTap);
  }

  Future<void> _init(NotificationTap? onTap) async {
    try {
      await _plugin.initialize(
        // v22 moved every one of these to a NAMED argument. Worth
        // noting: `flutter analyze` accepted the positional form and
        // only the compiler rejected it, which is the same gap
        // `flutter build` exists to close.
        settings: const InitializationSettings(
          // The launcher icon doubles as the notification icon. A
          // dedicated white-on-transparent asset would be better on
          // Android and is worth doing before release; using the
          // launcher icon is the honest interim, not a silent choice.
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
          iOS: DarwinInitializationSettings(
            // Asked explicitly later, so the first launch does not open
            // with a permission dialog before the user knows what the
            // app is.
            requestAlertPermission: false,
            requestBadgePermission: false,
            requestSoundPermission: false,
          ),
          macOS: DarwinInitializationSettings(
            requestAlertPermission: false,
            requestBadgePermission: false,
            requestSoundPermission: false,
          ),
        ),
        onDidReceiveNotificationResponse: (response) =>
            onTap?.call(response.payload),
      );
      final locale = await _currentLocale();
      await _createChannels(lookupAppLocalizations(locale));
      _channelsLocale = locale;
      _ready = true;
      // A tap that LAUNCHED the app never reaches the callback above — it
      // happened before there was one. The plugin keeps it for us.
      if (onTap != null) {
        final launch = await _plugin.getNotificationAppLaunchDetails();
        if (launch?.didNotificationLaunchApp ?? false) {
          onTap(launch!.notificationResponse?.payload);
        }
      }
    } catch (e) {
      // A device that cannot do notifications must not take the app
      // down with it. Every post below is a no-op after this.
      log.w('[notifications] init failed: $e');
    } finally {
      // Cleared either way: a failed init should be retryable rather
      // than latched off for the life of the process.
      _initializing = null;
    }
  }

  Future<Locale> _currentLocale() async {
    try {
      return await _locale();
    } catch (_) {
      return const Locale('en');
    }
  }

  /// The strings for the language the app is in right now.
  ///
  /// Resolved per post, not once, so a change of language shows on the
  /// very next notification. Android fixes a channel's name when the
  /// channel is created, and the name and description are the one thing
  /// an app may still update by creating it again — so a change of
  /// language re-creates the channels too, and system settings follow.
  Future<AppLocalizations> _strings() async {
    final locale = await _currentLocale();
    final t = lookupAppLocalizations(locale);
    if (locale != _channelsLocale) {
      try {
        await _createChannels(t);
        _channelsLocale = locale;
      } catch (e) {
        // Posting still works under the old names; try again next time.
        log.w('[notifications] could not rename channels: $e');
      }
    }
    return t;
  }

  static String _channelName(AppLocalizations t, String channel) =>
      switch (channel) {
        NotificationChannels.newChapters => t.notificationChannelNewChapters,
        NotificationChannels.progress => t.notificationChannelProgress,
        _ => t.notificationChannelDownloads,
      };

  Future<void> _createChannels(AppLocalizations t) async {
    final android = _android;
    if (android == null) return;
    await android.createNotificationChannel(
      AndroidNotificationChannel(
        NotificationChannels.newChapters,
        t.notificationChannelNewChapters,
        description: t.notificationChannelNewChaptersDescription,
        importance: Importance.defaultImportance,
      ),
    );
    await android.createNotificationChannel(
      AndroidNotificationChannel(
        NotificationChannels.progress,
        t.notificationChannelProgress,
        description: t.notificationChannelProgressDescription,
        // Low: a progress bar that pings and lights the screen for
        // something the user did not ask for in this moment is the
        // fastest way to get every channel muted.
        importance: Importance.low,
        showBadge: false,
      ),
    );
    await android.createNotificationChannel(
      AndroidNotificationChannel(
        NotificationChannels.downloads,
        t.notificationChannelDownloads,
        description: t.notificationChannelDownloadsDescription,
        importance: Importance.low,
        showBadge: false,
      ),
    );
  }

  @override
  Future<bool> isPermitted() async {
    try {
      final android = _android;
      if (android != null) {
        return await android.areNotificationsEnabled() ?? false;
      }
      // Desktop and iOS have no equivalent query here; assume allowed
      // and let a failed post be the (silent) answer.
      return true;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> request() async {
    try {
      final android = _android;
      if (android != null) {
        return await android.requestNotificationsPermission() ?? false;
      }
      final darwin = _plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >();
      if (darwin != null) {
        return await darwin.requestPermissions(alert: true, badge: true) ??
            false;
      }
      return true;
    } catch (e) {
      log.w('[notifications] permission request failed: $e');
      return false;
    }
  }

  @override
  Future<void> showNewChapters({
    required int novelId,
    required String novelTitle,
    required List<String> chapterNames,
    required int totalNew,
  }) async {
    if (!_ready) return;
    final t = await _strings();
    final listed = chapterNames.take(kMaxListedChapters).toList();
    final remaining = totalNew - listed.length;
    final lines = [
      ...listed,
      if (remaining > 0) t.notificationMoreChapters(remaining),
    ];

    await _post(
      t,
      // Offsetting by the novel id keeps one notification PER NOVEL:
      // a second sweep updates that novel's entry rather than adding a
      // duplicate beside it.
      id: NotificationIds.newChaptersBase + novelId,
      title: novelTitle,
      body: lines.join('\n'),
      channel: NotificationChannels.newChapters,
      payload: jsonEncode({'type': 'novel', 'id': novelId}),
      style: InboxStyleInformation(lines, contentTitle: novelTitle),
      group: NotificationChannels.newChaptersGroup,
    );
  }

  @override
  Future<void> showNewChaptersSummary({
    required int novelCount,
    required int chapterCount,
  }) async {
    if (!_ready) return;
    final t = await _strings();
    await _post(
      t,
      id: NotificationIds.newChaptersSummary,
      title: t.notificationNewChaptersTitle,
      body: t.notificationNewChaptersSummary(
        t.notificationChapterCount(chapterCount),
        t.notificationNovelCount(novelCount),
      ),
      channel: NotificationChannels.newChapters,
      payload: jsonEncode({'type': 'updates'}),
      group: NotificationChannels.newChaptersGroup,
      isGroupSummary: true,
    );
  }

  @override
  Future<void> showSweepProgress({
    required String novelTitle,
    required int current,
    required int total,
  }) async {
    if (!_ready) return;
    final t = await _strings();
    await _post(
      t,
      id: NotificationIds.librarySweepProgress,
      title: t.notificationChannelProgress,
      body: novelTitle,
      channel: NotificationChannels.progress,
      // Ongoing + not-dismissible while it runs, so it behaves like the
      // task it represents rather than a message.
      ongoing: true,
      autoCancel: false,
      progress: (current: current, total: total),
    );
  }

  @override
  Future<void> showSweepFailed({required int failedCount}) async {
    if (!_ready) return;
    final t = await _strings();
    await _post(
      t,
      id: NotificationIds.librarySweepError,
      title: t.notificationSweepFailedTitle,
      body: t.notificationSweepFailedBody(failedCount),
      channel: NotificationChannels.progress,
      // Straight to the list of what failed, as Mihon's opens its log.
      payload: jsonEncode({'type': 'updateErrors'}),
    );
  }

  @override
  Future<void> showDownloadProgress({
    required String chapterName,
    required int current,
    required int total,
  }) async {
    if (!_ready) return;
    final t = await _strings();
    await _post(
      t,
      id: NotificationIds.downloadProgress,
      title: t.notificationDownloading,
      body: chapterName,
      channel: NotificationChannels.downloads,
      ongoing: true,
      autoCancel: false,
      progress: (current: current, total: total),
    );
  }

  @override
  Future<void> showDownloadsComplete({
    required int completed,
    required int failed,
  }) async {
    if (!_ready) return;
    final t = await _strings();
    await _post(
      t,
      id: NotificationIds.downloadComplete,
      title: failed == 0
          ? t.notificationDownloadsFinished
          : t.notificationDownloadsFinishedWithErrors,
      body: failed == 0
          ? t.notificationDownloadsDoneBody(completed)
          : t.notificationDownloadsPartialBody(completed, failed),
      channel: NotificationChannels.downloads,
      payload: jsonEncode({'type': 'downloads'}),
    );
  }

  Future<void> _post(
    AppLocalizations t, {
    required int id,
    required String title,
    required String body,
    required String channel,
    String? payload,
    StyleInformation? style,
    String? group,
    bool isGroupSummary = false,
    bool ongoing = false,
    bool autoCancel = true,
    ({int current, int total})? progress,
  }) async {
    try {
      await _plugin.show(
        id: id,
        title: title,
        body: body,
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            channel,
            _channelName(t, channel),
            styleInformation: style,
            groupKey: group,
            setAsGroupSummary: isGroupSummary,
            // Only the summary makes a sound; the children arriving
            // under it stay silent, or a sweep that found six novels
            // buzzes six times.
            groupAlertBehavior: GroupAlertBehavior.summary,
            ongoing: ongoing,
            autoCancel: autoCancel,
            showProgress: progress != null,
            maxProgress: progress?.total ?? 0,
            progress: progress?.current ?? 0,
            onlyAlertOnce: ongoing,
          ),
          iOS: const DarwinNotificationDetails(),
          macOS: const DarwinNotificationDetails(),
        ),
        payload: payload,
      );
    } catch (e) {
      log.w('[notifications] post failed: $e');
    }
  }

  @override
  Future<void> cancel(int id) async {
    if (!_ready) return;
    try {
      await _plugin.cancel(id: id);
    } catch (_) {}
  }

  @override
  Future<void> cancelAll() async {
    if (!_ready) return;
    try {
      await _plugin.cancelAll();
    } catch (_) {}
  }
}

/// No-op implementation for platforms and tests where posting is either
/// impossible or beside the point.
class NoopNotificationService implements NotificationService {
  const NoopNotificationService();

  @override
  Future<void> init({NotificationTap? onTap}) async {}
  @override
  Future<bool> isPermitted() async => false;
  @override
  Future<bool> request() async => false;
  @override
  Future<void> showNewChapters({
    required int novelId,
    required String novelTitle,
    required List<String> chapterNames,
    required int totalNew,
  }) async {}
  @override
  Future<void> showNewChaptersSummary({
    required int novelCount,
    required int chapterCount,
  }) async {}
  @override
  Future<void> showSweepProgress({
    required String novelTitle,
    required int current,
    required int total,
  }) async {}
  @override
  Future<void> showSweepFailed({required int failedCount}) async {}
  @override
  Future<void> showDownloadProgress({
    required String chapterName,
    required int current,
    required int total,
  }) async {}
  @override
  Future<void> showDownloadsComplete({
    required int completed,
    required int failed,
  }) async {}
  @override
  Future<void> cancel(int id) async {}
  @override
  Future<void> cancelAll() async {}
}

final notificationServiceProvider = Provider<NotificationService>((ref) {
  // Notifications only exist where there is a shade to put them in.
  // Windows and Linux have no binding in this plugin, and a service
  // that throws on every call would need a guard at every call site.
  if (kIsWeb) return const NoopNotificationService();
  switch (defaultTargetPlatform) {
    case TargetPlatform.android:
    case TargetPlatform.iOS:
    case TargetPlatform.macOS:
      return LocalNotificationService(
        locale: () => resolveNotificationLocale(
          AppSettingsService(ref.read(databaseProvider)),
        ),
      );
    case TargetPlatform.windows:
    case TargetPlatform.linux:
    case TargetPlatform.fuchsia:
      return const NoopNotificationService();
  }
});
