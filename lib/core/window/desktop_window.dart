// Desktop window chrome. Hides the native OS title bar so the app can
// render its own (see `WindowTitleBar`). Windows / Linux / macOS only —
// a no-op on mobile and web.
//
// `desktopWindowReady` gates the custom title bar: it only mounts once the
// native frame has actually been hidden. In widget tests `main` never
// runs, so the flag stays false and the window-plugin method channels are
// never touched — the app boots headless exactly as before.

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show Size;
import 'package:window_manager/window_manager.dart';

/// Set true once [initDesktopWindow] has hidden the native title bar.
bool desktopWindowReady = false;

/// Desktop platforms where we swap the native title bar for a custom one.
bool get isDesktopPlatform =>
    !kIsWeb &&
    (defaultTargetPlatform == TargetPlatform.windows ||
        defaultTargetPlatform == TargetPlatform.linux ||
        defaultTargetPlatform == TargetPlatform.macOS);

/// Hides the OS caption, sizes + centers the window, then shows it.
/// Called from `main` before `runApp`. Safe on any platform — returns
/// immediately off desktop.
Future<void> initDesktopWindow() async {
  if (!isDesktopPlatform) return;
  await windowManager.ensureInitialized();
  const options = WindowOptions(
    size: Size(1120, 760),
    minimumSize: Size(480, 600),
    center: true,
    title: 'Waraq',
    // Hide the OS caption but keep the resize border (NOT fully frameless):
    // the custom bar owns move/min/max/close, the border still handles
    // edge-resize + OS window snapping.
    titleBarStyle: TitleBarStyle.hidden,
    windowButtonVisibility: false,
  );
  await windowManager.waitUntilReadyToShow(options, () async {
    await windowManager.show();
    await windowManager.focus();
  });
  desktopWindowReady = true;
}
