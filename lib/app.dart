// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Top-level app widget.
//
// Phase 1.1: ProviderScope bootstrap.
// Phase 1.3: light/dark theme.
// Phase 1.4: l10n (en + ar).
// Phase 1.6: MaterialApp.router with go_router + 5 shell branches.
// Phase 1.7: AdaptiveShellScaffold replaces the bootstrap shell.
// Theme: `themeMode` from the user's `app_theme_mode` setting; both
// themes in their colour theme, the dark one black if they turned pure
// black on (Settings → Appearance).

import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'core/database/database_provider.dart';
import 'core/plugins/plugin_trust_service.dart';
import 'core/security/app_lock_gate.dart';
import 'features/onboarding/ui/onboarding_gate.dart';
import 'core/notifications/notification_routes.dart';
import 'core/notifications/notification_service.dart';
import 'core/utils/logger.dart';
import 'features/updates/data/background_updates.dart';
import 'features/updates/data/library_update_controller.dart';
import 'features/updates/data/update_scheduler.dart';
import 'features/downloads/data/download_service.dart';
import 'widgets/app_toast.dart';
import 'widgets/app_state_banners.dart';
import 'features/downloads/data/reindex_status.dart';
import 'features/local_source/data/local_library_service.dart';
import 'core/router/app_router.dart';
import 'features/backup/data/auto_backup_service.dart';
import 'core/settings/app_settings_service.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/app_color_theme.dart';
import 'core/window/desktop_window.dart';
import 'l10n/app_localizations_delegates.dart';
import 'l10n/generated/app_localizations.dart';
import 'widgets/window_title_bar.dart';
import 'features/app_update/data/app_update_controller.dart';
import 'features/app_update/ui/app_update_section.dart';

/// Custom scroll behaviour that lets the mouse drag-scroll lists +
/// trigger `RefreshIndicator` pull-to-refresh on desktop. Without
/// this, the default Material behaviour only allows touch + trackpad
/// + stylus drags — clicking-and-dragging with a mouse does nothing.
class _DragEverywhereScrollBehavior extends MaterialScrollBehavior {
  const _DragEverywhereScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => const {
    PointerDeviceKind.touch,
    PointerDeviceKind.mouse,
    PointerDeviceKind.trackpad,
    PointerDeviceKind.stylus,
    PointerDeviceKind.invertedStylus,
  };
}

class NovelApp extends ConsumerStatefulWidget {
  const NovelApp({super.key});

  @override
  ConsumerState<NovelApp> createState() => _NovelAppState();
}

class _NovelAppState extends ConsumerState<NovelApp>
    with WidgetsBindingObserver {
  late final GoRouter _router;

  /// The app-wide messenger, for news that is not about any one screen —
  /// the end of a library update the user started.
  final _messengerKey = GlobalKey<ScaffoldMessengerState>();

  /// Looks for a new version of Waraq hourly while it is open; the check
  /// itself only runs when switched on and a day has passed.
  Timer? _appUpdateTimer;

  /// The new version the toast already announced: said once per version,
  /// not again at every daily check.
  String? _announcedUpdate;

  @override
  void initState() {
    super.initState();
    _router = createAppRouter();
    WidgetsBinding.instance.addObserver(this);
    // Automatic backup, checked once per launch. Deferred past the first
    // frame so it never delays startup, and `runIfDue` is a no-op unless
    // the user turned it on AND the interval has elapsed. Failures are
    // swallowed inside the service — a backup must never break app start.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(ref.read(autoBackupServiceProvider).runIfDue());
      // New versions of Waraq itself (Windows setup, Android APK): did the
      // last update land, then a check if one is due.
      if (appUpdateSupported) {
        unawaited(() async {
          final updates = ref.read(appUpdateProvider.notifier);
          await updates.confirmStart();
          if (!mounted) return;
          // Test builds only (docs/RELEASING.md, "Testing an update"): an
          // update the test asked for, with no one to tap Update.
          if (await ref.read(selfUpdaterProvider).takeTestTrigger()) {
            await updates.check(manual: true);
            if (mounted) await updates.update();
            return;
          }
          if (mounted) await updates.checkIfDue();
        }());
        _appUpdateTimer = Timer.periodic(const Duration(hours: 1), (_) {
          if (mounted) {
            unawaited(ref.read(appUpdateProvider.notifier).checkIfDue());
          }
        });
      }
      // Adopt whatever plugins are already installed as trusted. MUST
      // run before the user can reach Browse: without it, turning on
      // plugin-code verification would refuse to run every plugin an
      // existing user already had, which is a broken app, not a
      // security feature. Idempotent — only fills in missing records.
      unawaited(
        PluginTrustService(
          ref.read(databaseProvider),
        ).backfillExisting().catchError((Object _) => 0),
      );
      // Orphaned `downloading` rows, recovered ONCE here rather than on
      // every database open — the background library check opens its
      // own connection, and doing this there would fail live downloads
      // in the foreground app.
      unawaited(
        ref
            .read(databaseProvider)
            .recoverInterruptedDownloads()
            .catchError((Object _) => 0),
      );
      unawaited(_sweepDownloads());

      // Apply FLAG_SECURE before anything sensitive can be drawn.
      // Logged on failure rather than left to the zone guard: this one
      // failing SILENTLY means the user believes screenshots are
      // blocked while they are not, which is the worst way for a
      // security setting to break.
      unawaited(() async {
        try {
          final settings = ref.read(appSettingsServiceProvider);
          final secure = await settings.getSecureScreen();
          if (secure) {
            await ref.read(appLockServiceProvider).setSecureScreen(true);
          }
        } catch (e) {
          log.e('[security] could not apply the secure-screen flag: $e');
        }
      }());

      // Bring the notification service up. Without this it is INERT in
      // the foreground app: every post method opens with
      // `if (!_ready) return`, `_ready` is set only inside `init`, and
      // the only other callers are the onboarding step (once per
      // install) and the background worker (a different container). So
      // download notifications silently never fired, while Settings
      // showed the switches on and the OS permission granted — and the
      // background sweep DID work, which is what hid it.
      //
      // `init` is re-entrant and swallows platform failures, so this is
      // safe on every platform including the ones with no binding.
      //
      // It is also where taps get wired — this is the first init in this
      // engine, and only the first caller's handler is kept. Without it a
      // tap on "3 new chapters in X" opened the app and went nowhere.
      unawaited(
        ref
            .read(notificationServiceProvider)
            .init(onTap: _openNotification)
            .catchError((Object e) {
              log.w('[notifications] init failed: $e');
            }),
      );

      // Re-apply the background schedule from what is stored. Setting it
      // in Settings schedules it once; nothing re-created it after an
      // app-data clear or an OEM "optimisation" dropped the WorkManager
      // queue, so the setting could read "Daily" while nothing ran.
      unawaited(() async {
        // Registration FIRST — `syncUpdateSchedule` enqueues work and
        // needs WorkManager initialised to do it. Both moved off the
        // pre-`runApp` path: WorkManager's init is not free, and nothing
        // it does is needed to draw the first frame.
        await registerBackgroundUpdates();
        // `ref` after an await needs this: Riverpod THROWS (not asserts)
        // on a disposed element. Unreachable in production — this is the
        // root widget — but a widget test that unmounts while the real
        // WorkManager channel is still in flight would fail on an
        // unawaited StateError.
        if (!mounted) return;
        await syncUpdateSchedule(
          settings: ref.read(appSettingsServiceProvider),
          scheduler: ref.read(updateSchedulerProvider),
        );
      }());
    });
  }

  void _showAppUpdateOffer(String version) {
    final messenger = _messengerKey.currentState;
    final context = _messengerKey.currentContext;
    if (messenger == null || context == null) return;
    final t = AppLocalizations.of(context);
    messenger.showInfoToast(
      t.appUpdateAvailable(version),
      actionLabel: t.appUpdateView,
      onAction: () => unawaited(_router.push<void>('/more/about')),
    );
  }

  void _showUpdateOutcome(LibraryUpdateOutcome outcome) {
    final messenger = _messengerKey.currentState;
    final context = _messengerKey.currentContext;
    if (messenger == null || context == null) return;
    final t = AppLocalizations.of(context);
    if (!outcome.crashed && outcome.allSkipped) {
      // Not an error: the refresh worked and found every novel skipped.
      // Say so, and where the rules are.
      messenger.showInfoToast(
        t.libraryUpdateAllSkipped(outcome.skipped),
        actionLabel: t.settingsTitle,
        onAction: () =>
            unawaited(_router.push<void>('/more/settings/notifications')),
      );
      return;
    }
    messenger.showErrorToast(
      outcome.crashed
          ? t.libraryUpdateCrashed
          : t.notificationSweepFailedBody(outcome.failed),
      actionLabel: outcome.failed > 0 ? t.updatesViewErrors : null,
      onAction: outcome.failed > 0
          ? () => unawaited(_router.push<void>(kUpdateErrorsRoute))
          : null,
    );
  }

  /// Takes a tapped notification to what it is about.
  void _openNotification(String? payload) {
    final route = notificationRouteFor(payload);
    if (route == null || !mounted) return;
    final go = route.go;
    final push = route.push;
    if (go != null) _router.go(go);
    if (push != null) unawaited(_router.push<void>(push));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // RESUME matters more than cold start for this. The real sequence is
    // "leave the app, delete files in a file manager, come back" — a
    // startup-only sweep would not notice until the app was killed and
    // relaunched, which on Android may be days.
    if (state == AppLifecycleState.resumed) unawaited(_sweepDownloads());
  }

  /// Reconciles the download table against the folder on disk, subject
  /// to the user's chosen frequency.
  ///
  /// Chapters live somewhere the user can empty from a file manager, so
  /// without this a deleted chapter keeps claiming to be downloaded —
  /// and can't be re-downloaded, because the queue skips rows already
  /// marked done. Silent by design: a background correctness sweep must
  /// never surface an error, and its progress is communicated by the
  /// banner rather than a dialog.
  Future<void> _sweepDownloads() async {
    try {
      final service = await ref.read(downloadServiceProvider.future);
      // Chapters the background library update queued while the app was
      // away: that engine can only write the rows, so start them here.
      await service.resumeQueue();
      await ref.read(reindexStatusProvider.notifier).track(() async {
        // The user's own folder first: a novel imported from `local/`
        // needs its rows to exist before the download reconcile runs,
        // or its files would look like orphans for one whole sweep.
        final local = await ref.read(localLibraryServiceProvider.future);
        // Throttled: this runs on EVERY resume. See kLocalRescanInterval.
        await local.scanIfStale();
        return service.reindexIfStale();
      });
    } catch (_) {
      // Intentionally swallowed.
    }
  }

  @override
  void dispose() {
    _appUpdateTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Default to `system` until the first DB read resolves — the
    // stream emits within one frame on cold start, so the user never
    // sees a flash of the wrong theme in practice.
    final appThemeMode =
        ref.watch(appThemeModeProvider).valueOrNull ?? AppThemeMode.system;
    final colors =
        ref.watch(appThemeChoiceProvider).valueOrNull ??
        AppThemeChoice.fallback;
    // `null` ⇒ follow the system locale.
    final locale = ref.watch(appLocaleProvider).valueOrNull;
    // An update the user started and watched ends without a notification
    // (they were looking); if it failed, say so wherever they are now.
    ref.listen(libraryUpdateControllerProvider, (previous, next) {
      if (previous?.isRunning != true || next.isRunning) return;
      final outcome = next.lastOutcome;
      if (outcome == null || !outcome.worthTelling) return;
      _showUpdateOutcome(outcome);
    });
    // A new version of Waraq: said once per version, wherever the person is.
    ref.listen(appUpdateProvider, (previous, next) {
      final version = next.release?.version;
      if (!next.offer || version == null) return;
      if (version == _announcedUpdate) return;
      _announcedUpdate = version;
      _showAppUpdateOffer(version);
    });
    return MaterialApp.router(
      scaffoldMessengerKey: _messengerKey,
      debugShowCheckedModeBanner: false,
      onGenerateTitle: (ctx) => AppLocalizations.of(ctx).appName,
      theme: buildLightTheme(theme: colors.theme),
      darkTheme: buildDarkTheme(
        theme: colors.theme,
        pureBlack: colors.pureBlack,
      ),
      themeMode: resolveThemeMode(appThemeMode),
      locale: locale,
      localizationsDelegates: kAppLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      // Mouse-drag scrolling + pull-to-refresh on desktop. Without
      // this override, click-and-drag does nothing on Windows /
      // macOS / Linux — only touch + trackpad work.
      scrollBehavior: const _DragEverywhereScrollBehavior(),
      // On desktop, mount the custom title bar above every screen (the OS
      // caption is hidden in initDesktopWindow). `desktopWindowReady` keeps
      // it off in widget tests and until the native frame is actually gone.
      builder: (context, child) {
        Widget content = child ?? const SizedBox.shrink();
        if (isDesktopPlatform && desktopWindowReady) {
          content = Column(
            children: [
              const WindowTitleBar(),
              Expanded(child: content),
            ],
          );
        }
        // Transparent system bars for the edge-to-edge (full-screen) look,
        // with icon brightness following the theme so the clock + gesture
        // pill stay legible. AppBars still override the STATUS bar per
        // screen; this owns the (bottom) navigation-bar style.
        final brightness = Theme.of(context).brightness;
        final iconBrightness = brightness == Brightness.dark
            ? Brightness.light
            : Brightness.dark;
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: SystemUiOverlayStyle(
            statusBarColor: Colors.transparent,
            statusBarIconBrightness: iconBrightness,
            statusBarBrightness: brightness,
            systemNavigationBarColor: Colors.transparent,
            systemNavigationBarIconBrightness: iconBrightness,
            systemNavigationBarContrastEnforced: false,
          ),
          // The lock cover sits ABOVE the desktop title bar and every
          // route — anything rendered below it would be visible in the
          // app-switcher thumbnail, which is one of the things the lock
          // is for.
          //
          // First-run setup sits INSIDE the lock (nothing renders above
          // the cover) and OUTSIDE the banners, which describe states of
          // an app the user has not finished setting up yet.
          child: AppLockGate(
            child: OnboardingGate(child: AppStateBanners(child: content)),
          ),
        );
      },
      routerConfig: _router,
    );
  }
}
