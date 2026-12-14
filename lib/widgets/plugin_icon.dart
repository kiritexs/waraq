// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Reusable source/plugin icon. Renders the plugin's icon (served by its
// repo, stored as `Plugin.iconPath`) in a rounded frame, falling back to
// the generic extension glyph while loading, on error, or when the plugin
// has no icon. Used by the Sources / Extensions / Available lists so they
// all render identically.
//
// When [pluginId] is supplied (an INSTALLED plugin), the icon is served
// from a locally-saved file first — offline-proof and instant, exactly
// like how library covers persist (`CoverStorageService`). The first time
// an installed plugin's icon is shown it's cached to disk in the
// background; thereafter it renders from the file. Not-yet-installed
// ("Available") rows leave [pluginId] null and stay network-only.

import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/plugins/plugin_icon_storage_service.dart';
import 'app_icon.dart';
import 'guarded_network_image.dart';

class PluginIcon extends ConsumerStatefulWidget {
  const PluginIcon({
    super.key,
    required this.url,
    this.pluginId,
    this.size = 40,
    this.enabled = true,
  });

  /// Absolute icon URL, or null/empty to show the fallback glyph.
  final String? url;

  /// Installed plugin id. When set, a locally-saved icon (if any) is
  /// preferred over [url], and the icon is cached to disk on first show.
  /// Null for Available (not-yet-installed) rows.
  final String? pluginId;

  final double size;

  /// Dim the icon (disabled plugins) — matches the greyed row text.
  final bool enabled;

  @override
  ConsumerState<PluginIcon> createState() => _PluginIconState();
}

class _PluginIconState extends ConsumerState<PluginIcon> {
  @override
  void initState() {
    super.initState();
    _cacheIfNeeded();
  }

  @override
  void didUpdateWidget(PluginIcon oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.pluginId != widget.pluginId || oldWidget.url != widget.url) {
      _cacheIfNeeded();
    }
  }

  /// Persist the icon locally the first time an installed plugin's icon is
  /// shown, so later renders / sessions serve the file (instant + offline).
  /// No-op when there's no id/url, it's already saved, or the store isn't
  /// ready yet (the provider's backfill covers the not-ready case).
  void _cacheIfNeeded() {
    final id = widget.pluginId;
    final u = widget.url?.trim();
    if (id == null || u == null || u.isEmpty) return;
    final store = ref.read(pluginIconStorageProvider).valueOrNull;
    if (store == null || store.hasIcon(id)) return;
    unawaited(store.saveIcon(id: id, iconUrl: u));
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final radius = BorderRadius.circular(widget.size * 0.22);
    final fallback = _fallback(scheme, radius);

    final id = widget.pluginId;
    if (id != null) {
      // `initState`'s cache attempt runs BEFORE this build kicks off the
      // storage provider, so it's a no-op on first mount (store still null).
      // Re-attempt the save the moment the service resolves — otherwise the
      // icon is only ever persisted by the one-shot backfill, and a plugin
      // installed after that ran would never get cached (→ works online via
      // the network fallback, glyph offline).
      ref.listen(pluginIconStorageProvider, (_, next) {
        if (next.hasValue) _cacheIfNeeded();
      });
      // `valueOrNull` stays null until the service finishes init (or forever
      // in widget tests where path_provider is absent) — both degrade to the
      // network path below.
      final store = ref.watch(pluginIconStorageProvider).valueOrNull;
      if (store != null) {
        // Rebuild on the service's `revision` so an icon saved DURING this
        // session flips the widget from network → local without a restart.
        return ValueListenableBuilder<int>(
          valueListenable: store.revision,
          builder: (context, _, _) {
            final localPath = store.localPathFor(id);
            if (localPath == null) return _network(fallback, radius);
            return ClipRRect(
              borderRadius: radius,
              child: Opacity(
                opacity: widget.enabled ? 1 : 0.4,
                child: Image.file(
                  File(localPath),
                  width: widget.size,
                  height: widget.size,
                  fit: BoxFit.cover,
                  gaplessPlayback: true,
                  // Corrupt/partial file → fall through to the network image
                  // rather than a broken-image glyph.
                  errorBuilder: (_, _, _) => _network(fallback, radius),
                ),
              ),
            );
          },
        );
      }
    }
    return _network(fallback, radius);
  }

  Widget _fallback(ColorScheme scheme, BorderRadius radius) {
    return Container(
      width: widget.size,
      height: widget.size,
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: radius,
      ),
      alignment: Alignment.center,
      child: Icon(
        AppIcons.extension,
        size: widget.size * 0.55,
        color: widget.enabled
            ? scheme.primary
            : Theme.of(context).disabledColor,
      ),
    );
  }

  Widget _network(Widget fallback, BorderRadius radius) {
    final u = widget.url?.trim();
    if (u == null || u.isEmpty) return fallback;
    return ClipRRect(
      borderRadius: radius,
      child: Opacity(
        opacity: widget.enabled ? 1 : 0.4,
        // `CachedNetworkImage` (not `Image.network`) is what makes icons
        // survive OFFLINE: flutter_cache_manager writes every fetched icon to
        // a disk cache, so a later render — including with no network —
        // serves the file without a request, exactly like NovelCover's covers.
        // Plain `Image.network` only fills the in-memory cache, so it dropped
        // to the glyph on every cold start / offline session. The permanent
        // `Image.file` tier above still wins first for installed plugins.
        // The icon cache: it trusts the hosts of the user's repositories,
        // so one served from their own PC still shows its icons.
        child: GuardedNetworkImage.pluginIcon(
          url: u,
          width: widget.size,
          height: widget.size,
          fit: BoxFit.cover,
          // Same glyph while loading, on error, and on an offline cache miss
          // — no size jump, never a broken-image box (mirrors the old
          // loadingBuilder / errorBuilder behaviour).
          placeholder: (_, _) => fallback,
          errorWidget: (_, _, _) => fallback,
          // Decode small — the icon paints at `size` logical px; ~3× covers
          // hi-DPI. The disk cache keeps full resolution regardless.
          memCacheWidth: (widget.size * 3).round(),
        ),
      ),
    );
  }
}
