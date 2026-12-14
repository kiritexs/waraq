// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Custom desktop window title bar — replaces the native OS caption (hidden
// in `initDesktopWindow`). Left: app icon + name in a drag-to-move region
// (double-click toggles maximize). Right: minimize / maximize-restore /
// close, styled to the app palette (close hovers Windows-red). Forced LTR
// so the window buttons stay top-right even under Arabic (RTL).
//
// Mounted by the MaterialApp `builder` only on desktop, and only once the
// native frame was actually hidden (`desktopWindowReady`).

import 'package:material_ui/material_ui.dart';
import 'package:window_manager/window_manager.dart';

import '../core/window/desktop_window.dart';
import '../l10n/generated/app_localizations.dart';

/// Height of the custom title bar in logical pixels.
const double kWindowTitleBarHeight = 40;

class WindowTitleBar extends StatefulWidget {
  const WindowTitleBar({super.key});

  @override
  State<WindowTitleBar> createState() => _WindowTitleBarState();
}

class _WindowTitleBarState extends State<WindowTitleBar> {
  final Window? _window = appWindow;
  ListenerId? _listener;
  bool _maximized = false;

  @override
  void initState() {
    super.initState();
    final window = _window;
    if (window == null) return;
    _maximized = window.isMaximized;
    // Maximize state can change from outside this bar too (OS snapping,
    // a double-click on the edge, Win+Up), so follow the window's events
    // rather than only our own buttons.
    _listener = window.addListener((event) {
      if (event is WindowMaximizedEvent ||
          event is WindowRestoredEvent ||
          event is WindowResizedEvent) {
        final m = window.isMaximized;
        if (mounted && m != _maximized) setState(() => _maximized = m);
      }
    });
  }

  @override
  void dispose() {
    final listener = _listener;
    if (listener != null) _window?.removeListener(listener);
    super.dispose();
  }

  void _toggleMaximize() {
    final window = _window;
    if (window == null) return;
    if (window.isMaximized) {
      window.unmaximize();
    } else {
      window.maximize();
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final t = AppLocalizations.of(context);
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Material(
        color: scheme.surface,
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(color: scheme.outlineVariant, width: 1),
            ),
          ),
          child: SizedBox(
            height: kWindowTitleBarHeight,
            child: Row(
              children: [
                Expanded(
                  child: GestureDetector(
                    onDoubleTap: _toggleMaximize,
                    child: DragToMoveArea(
                      child: Row(
                        children: [
                          const SizedBox(width: 12),
                          Icon(
                            Icons.menu_book_rounded,
                            size: 15,
                            color: scheme.onSurfaceVariant,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            t.appName,
                            style: Theme.of(context).textTheme.labelMedium
                                ?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                  fontWeight: FontWeight.w600,
                                  letterSpacing: 0.2,
                                ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                _CaptionButton(
                  icon: Icons.horizontal_rule,
                  onPressed: () => _window?.minimize(),
                ),
                _CaptionButton(
                  icon: _maximized ? Icons.filter_none : Icons.crop_square,
                  iconSize: _maximized ? 12 : 14,
                  onPressed: _toggleMaximize,
                ),
                _CaptionButton(
                  icon: Icons.close,
                  danger: true,
                  onPressed: () => _window?.close(),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A single caption button (min / max / close). Hover fills the app's
/// subtle surface tint, except `danger` (close) which fills Windows-red
/// with a white glyph — the one place a saturated colour is right.
class _CaptionButton extends StatefulWidget {
  const _CaptionButton({
    required this.icon,
    required this.onPressed,
    this.danger = false,
    this.iconSize = 16,
  });

  final IconData icon;
  final VoidCallback onPressed;
  final bool danger;
  final double iconSize;

  @override
  State<_CaptionButton> createState() => _CaptionButtonState();
}

class _CaptionButtonState extends State<_CaptionButton> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final hoverBg = widget.danger
        ? const Color(0xFFC42B1C)
        : scheme.onSurface.withValues(alpha: 0.08);
    final iconColor = (_hover && widget.danger)
        ? Colors.white
        : scheme.onSurfaceVariant;
    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: widget.onPressed,
        child: Container(
          width: 46,
          height: kWindowTitleBarHeight,
          alignment: Alignment.center,
          color: _hover ? hoverBg : Colors.transparent,
          child: Icon(widget.icon, size: widget.iconSize, color: iconColor),
        ),
      ),
    );
  }
}
