// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// License: https://github.com/kiritexs/waraq/blob/main/LICENSE

// Persistent strips across the very top of the app, one per active mode.
//
// WHY A BANNER AND NOT AN ICON
// ----------------------------
// Downloaded-only and incognito change what the app DOES — one refuses
// every source fetch, the other stops recording anything you read. Both
// are easy to switch on and then forget, and both produce symptoms that
// look like bugs when you have forgotten: "the source is broken",
// "history stopped working". A mode with invisible, confusing symptoms
// needs a visible cause, and a small icon in a corner is not it.
//
// So: a full-width strip that sits above everything, is impossible to
// miss, and stays until the mode is off. Mihon does the same, stacked in
// the same way, and a persistent strip is the standard idiom for
// "you are in a modified state" (recording indicators, VPN bars).
//
// Reindexing is here too, but as a TRANSIENT strip: it explains a pause
// that would otherwise look like a freeze, and it explains a download
// badge disappearing (which is a correction, not a fault).

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/settings/app_settings_service.dart';
import '../features/downloads/data/reindex_status.dart';
import '../l10n/generated/app_localizations.dart';

class AppStateBanners extends ConsumerWidget {
  const AppStateBanners({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final downloadedOnly =
        ref.watch(downloadedOnlyModeProvider).valueOrNull ?? false;
    final incognito = ref.watch(incognitoModeProvider).valueOrNull ?? false;
    final reindexing = ref.watch(reindexStatusProvider);

    final anyVisible = reindexing || downloadedOnly || incognito;

    return Column(
      children: [
        // The WHOLE strip collapses as one, inset included — otherwise
        // the status-bar padding would snap in and out while the banner
        // itself animated, and the page below would jump.
        _Collapsible(
          visible: anyVisible,
          child: Padding(
            // The strip owns the notch area while it is up, which is
            // what makes it read as app chrome rather than page content
            // that might scroll away.
            padding: EdgeInsets.only(top: MediaQuery.paddingOf(context).top),
            child: Column(
              children: [
                // Transient first, so the two persistent modes keep a
                // stable position as it comes and goes.
                _Collapsible(
                  visible: reindexing,
                  child: _Banner(
                    label: t.bannerReindexing,
                    icon: Icons.sync,
                    background: scheme.secondaryContainer,
                    foreground: scheme.onSecondaryContainer,
                    showSpinner: true,
                  ),
                ),
                _Collapsible(
                  visible: downloadedOnly,
                  child: _Banner(
                    label: t.bannerDownloadedOnly,
                    icon: Icons.cloud_off_outlined,
                    background: scheme.tertiaryContainer,
                    foreground: scheme.onTertiaryContainer,
                  ),
                ),
                _Collapsible(
                  visible: incognito,
                  child: _Banner(
                    label: t.bannerIncognito,
                    icon: Icons.visibility_off_outlined,
                    background: scheme.primaryContainer,
                    foreground: scheme.onPrimaryContainer,
                  ),
                ),
              ],
            ),
          ),
        ),
        Expanded(child: child),
      ],
    );
  }
}

/// How long a banner takes to open or close.
///
/// Short on purpose. This is chrome reacting to a toggle the user just
/// flipped, not a transition they should watch — anything slower reads
/// as lag rather than polish.
const Duration kBannerAnimation = Duration(milliseconds: 220);

/// Expands/collapses [child] vertically.
///
/// When hidden the child is NOT BUILT — it is replaced by a zero-height
/// box rather than merely being clipped or made transparent. That
/// matters twice over: a screen reader would otherwise announce a
/// banner that isn't on screen, and `find.text` would match a mode the
/// user has switched off.
class _Collapsible extends StatelessWidget {
  const _Collapsible({required this.visible, required this.child});

  final bool visible;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    // Honour the OS "remove animations" setting: for someone who has
    // asked for less motion, a strip sliding in is exactly the kind of
    // thing they turned off.
    //
    // Bypass AnimatedSize ENTIRELY rather than handing it a zero
    // duration — a zero-duration AnimatedSize asserts
    // ("A RenderAnimatedSize was mutated in its own performLayout"),
    // so the obvious implementation crashes for exactly the users who
    // asked for less motion.
    if (MediaQuery.disableAnimationsOf(context)) {
      return visible ? child : const SizedBox(width: double.infinity);
    }
    return ClipRect(
      child: AnimatedSize(
        duration: kBannerAnimation,
        // Asymmetric by design: opens with a decelerating curve so it
        // arrives gently, closes with an accelerating one so it gets out
        // of the way. Both are the standard "enter slow, exit fast"
        // pairing.
        curve: visible ? Curves.easeOutCubic : Curves.easeInCubic,
        // Anchored at the top so the strip unrolls downward instead of
        // sliding up from behind the page.
        alignment: Alignment.topCenter,
        child: visible
            ? child
            // Full width, zero height — the size AnimatedSize tweens to.
            : const SizedBox(width: double.infinity),
      ),
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({
    required this.label,
    required this.icon,
    required this.background,
    required this.foreground,
    this.showSpinner = false,
  });

  final String label;
  final IconData icon;
  final Color background;
  final Color foreground;
  final bool showSpinner;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      // Read out on its own rather than as part of whatever is below —
      // a screen reader user has no colour cue to fall back on.
      label: label,
      child: Container(
        width: double.infinity,
        color: background,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (showSpinner)
              SizedBox(
                width: 12,
                height: 12,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: foreground,
                ),
              )
            else
              Icon(icon, size: 14, color: foreground),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: foreground,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.2,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
