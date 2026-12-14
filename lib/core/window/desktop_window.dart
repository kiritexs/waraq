// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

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

/// The app's window, once [initDesktopWindow] has set it up; null off
/// desktop, in tests, and if the window could not be found.
Window? get appWindow =>
    desktopWindowReady ? WindowManager.instance.getCurrent() : null;

/// Hides the OS caption, sizes + centers the window, then shows it.
/// Called from `main` before `runApp`. Safe on any platform — returns
/// immediately off desktop.
///
/// window_manager 0.7 talks to the window directly (through nativeapi):
/// properties are set synchronously, so there is no `ensureInitialized`
/// or `waitUntilReadyToShow` any more — set what is wanted, then show.
Future<void> initDesktopWindow() async {
  if (!isDesktopPlatform) return;
  final window = WindowManager.instance.getCurrent();
  if (window == null) return;
  window.title = 'Waraq';
  window.setSize(const Size(1120, 760).toNative(), false);
  window.minimumSize = const Size(480, 600).toNative();
  window.center();
  // Hide the OS caption but keep the resize border (NOT fully frameless):
  // the custom bar owns move/min/max/close, the border still handles
  // edge-resize + OS window snapping.
  window.titleBarStyle = TitleBarStyle.hidden;
  window.isWindowControlButtonsVisible = false;
  window.show();
  window.focus();
  desktopWindowReady = true;
}
