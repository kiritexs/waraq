// Top-level app widget.
//
// Phase 1.1: ProviderScope bootstrap.
// Phase 1.3: light/dark theme.
// Phase 1.4: l10n (en + ar).
// Phase 1.6: MaterialApp.router with go_router + 5 shell branches.
// Phase 1.7: AdaptiveShellScaffold replaces the bootstrap shell.
// Phase 5c (now): `themeMode` + AMOLED dark variant resolved from
// the user's `app_theme_mode` setting (Settings → Appearance).

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'core/router/app_router.dart';
import 'core/settings/app_settings_service.dart';
import 'core/theme/app_theme.dart';
import 'l10n/generated/app_localizations.dart';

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

class _NovelAppState extends ConsumerState<NovelApp> {
  late final GoRouter _router;

  @override
  void initState() {
    super.initState();
    _router = createAppRouter();
  }

  @override
  void dispose() {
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
    final resolved = resolveThemeMode(appThemeMode);
    // `null` ⇒ follow the system locale.
    final locale = ref.watch(appLocaleProvider).valueOrNull;
    return MaterialApp.router(
      onGenerateTitle: (ctx) => AppLocalizations.of(ctx).appName,
      theme: buildLightTheme(),
      darkTheme: resolved.useAmoledDark ? buildAmoledTheme() : buildDarkTheme(),
      themeMode: resolved.materialMode,
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      // Mouse-drag scrolling + pull-to-refresh on desktop. Without
      // this override, click-and-drag does nothing on Windows /
      // macOS / Linux — only touch + trackpad work.
      scrollBehavior: const _DragEverywhereScrollBehavior(),
      routerConfig: _router,
    );
  }
}
