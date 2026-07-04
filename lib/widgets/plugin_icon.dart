// Reusable source/plugin icon. Renders the plugin's remote icon (served by
// its repo, stored as `Plugin.iconPath`) in a rounded frame, falling back
// to the generic extension glyph while loading, on error, or when the
// plugin has no icon. Used by the Sources / Extensions / Available lists so
// they all render identically.

import 'package:flutter/material.dart';

import 'app_icon.dart';

class PluginIcon extends StatelessWidget {
  const PluginIcon({
    super.key,
    required this.url,
    this.size = 40,
    this.enabled = true,
  });

  /// Absolute icon URL, or null/empty to show the fallback glyph.
  final String? url;
  final double size;

  /// Dim the icon (disabled plugins) — matches the greyed row text.
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final radius = BorderRadius.circular(size * 0.22);

    final fallback = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: radius,
      ),
      alignment: Alignment.center,
      child: Icon(
        AppIcons.extension,
        size: size * 0.55,
        color: enabled ? scheme.primary : Theme.of(context).disabledColor,
      ),
    );

    final u = url?.trim();
    if (u == null || u.isEmpty) return fallback;

    return ClipRRect(
      borderRadius: radius,
      child: Opacity(
        opacity: enabled ? 1 : 0.4,
        child: Image.network(
          u,
          width: size,
          height: size,
          fit: BoxFit.cover,
          gaplessPlayback: true,
          // Show the fallback glyph while the network image loads and if it
          // fails (repo offline / 404 / non-image) — never a broken-image
          // box or a layout jump.
          loadingBuilder: (ctx, child, progress) =>
              progress == null ? child : fallback,
          errorBuilder: (_, _, _) => fallback,
        ),
      ),
    );
  }
}
