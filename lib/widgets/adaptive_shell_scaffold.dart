// AdaptiveShellScaffold — responsive nav scaffold.
// See ARCHITECTURE.md §16.2 for the breakpoint contract.
//
//   < 600 dp        : _AppBottomNav — equal-width slots in a container
//                     whose SHAPE is a user setting (see
//                     `core/settings/nav_preferences.dart`).
//   600 – 840 dp    : NavigationRail collapsed (icons only)
//   > 840 dp        : NavigationRail extended (icons + labels)
//
// WHY THE TILES NO LONGER GROW
// ----------------------------
// The nav used to give the selected destination a tile that expanded to
// fit its label while the other four stayed icon-only. That is the
// Salomon pattern, and with five destinations it means the whole bar
// re-flows by roughly 90 logical pixels on every tap: the weight sits
// left on Library and right on More, and the four inactive icons get
// shoved around in between. It reads as unstable, and it was the thing
// that actually felt wrong about the bar.
//
// Every slot is now `Expanded` — one fifth of the width each, fixed. The
// selection is an indigo pill BEHIND THE ICON only, which travels
// between slots without moving anything. That single change is also what
// makes two container shapes cheap: both render identical tiles, so the
// touch target, the label cap, the RTL behaviour and the text-scaler
// clamp are solved once.

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show HapticFeedback, SystemNavigator;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/settings/app_settings_service.dart';
import '../core/settings/nav_preferences.dart';
import '../core/theme/spacing.dart';
import '../core/theme/theme_tokens.dart';
import '../l10n/generated/app_localizations.dart';
import 'app_icon.dart';
import 'nav_badges.dart';

/// Widest an active nav label may render, in logical pixels.
///
class AdaptiveShellScaffold extends ConsumerStatefulWidget {
  const AdaptiveShellScaffold({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  ConsumerState<AdaptiveShellScaffold> createState() =>
      _AdaptiveShellScaffoldState();
}

class _AdaptiveShellScaffoldState extends ConsumerState<AdaptiveShellScaffold> {
  // Window in which a second back-press on the Library tab confirms exit.
  static const Duration _kExitWindow = Duration(seconds: 2);

  // Timestamp of the last back-press while on Library. `null` == the
  // exit-prompt is not armed.
  DateTime? _lastBackPress;

  StatefulNavigationShell get _shell => widget.navigationShell;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final prefs = ref.watch(navPreferencesProvider);
    final destinations = _buildDestinations(context, prefs);

    final Widget layout = width < 600
        ? _BottomNavLayout(
            navigationShell: _shell,
            destinations: destinations,
            onSelected: _onDestinationSelected,
            prefs: prefs,
          )
        : _RailLayout(
            navigationShell: _shell,
            destinations: destinations,
            onSelected: _onDestinationSelected,
            wide: width > 840,
            prefs: prefs,
          );

    // Global system-back contract (Android / desktop). Without this, a
    // back press on any branch fell straight through to the OS and CLOSED
    // THE APP — go_router's StatefulShellRoute doesn't give branches a
    // back-to-first-tab behaviour on its own (Spanime hit + fixed the same
    // bug; see its MainShell). `canPop:false` routes every back press into
    // [_onBack]:
    //   1. keyboard up            → dismiss it
    //   2. not on Library (tab 0) → return to Library instead of exiting
    //   3. on Library, 1st press  → arm a 2 s "press back again" hint
    //   4. on Library, 2nd press  → leave the app
    // A full-screen route pushed ON TOP of the shell (novel / reader /
    // search / settings / migrate) sits ABOVE this PopScope on the root
    // navigator, so its own back pops it first — this only fires on a bare
    // tab with nothing pushed.
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _onBack();
      },
      child: layout,
    );
  }

  void _onDestinationSelected(int index) {
    _lastBackPress = null; // any tab tap disarms the exit prompt
    _shell.goBranch(
      index,
      // Tap the active tab again → pop to the branch's initial location.
      initialLocation: index == _shell.currentIndex,
    );
  }

  Future<void> _onBack() async {
    // 1. Keyboard always wins.
    final focus = FocusManager.instance.primaryFocus;
    if (MediaQuery.of(context).viewInsets.bottom > 0 &&
        (focus?.hasFocus ?? false)) {
      focus!.unfocus();
      return;
    }

    // 2. Not on Library → go there rather than exit.
    if (_shell.currentIndex != 0) {
      _lastBackPress = null;
      _shell.goBranch(0);
      return;
    }

    // 3. On Library — first press arms the exit hint.
    final now = DateTime.now();
    final last = _lastBackPress;
    if (last == null || now.difference(last) > _kExitWindow) {
      _lastBackPress = now;
      _showExitHint();
      return;
    }

    // 4. Second press within the window → leave the app.
    await SystemNavigator.pop();
  }

  void _showExitHint() {
    final t = AppLocalizations.of(context);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(t.pressBackAgainToExit),
          duration: _kExitWindow,
          behavior: SnackBarBehavior.floating,
          // Lift clear of the floating pill nav at the bottom.
          margin: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            0,
            AppSpacing.lg,
            110,
          ),
        ),
      );
  }

  /// The destinations to SHOW, each carrying the branch it selects.
  ///
  /// Hiding a tab removes the button, never the branch — the router
  /// still has five, `/updates` and `/history` still resolve, and More
  /// grows a row for whichever is hidden. Decoupling the display index
  /// from the branch index is what makes that safe: with a filtered
  /// list, position 2 is no longer branch 2.
  static List<_NavDest> _buildDestinations(
    BuildContext context,
    NavPreferences prefs,
  ) {
    final t = AppLocalizations.of(context);
    return [
      _NavDest(
        branch: 0,
        label: t.tabLibrary,
        icon: AppIcons.libraryOutlined,
        selectedIcon: AppIcons.librarySelected,
      ),
      if (prefs.showUpdates)
        _NavDest(
          branch: 1,
          label: t.tabUpdates,
          icon: AppIcons.updatesOutlined,
          selectedIcon: AppIcons.updatesSelected,
          badge: NavBadge.updates,
        ),
      if (prefs.showHistory)
        _NavDest(
          branch: 2,
          label: t.tabHistory,
          icon: AppIcons.historyOutlined,
          selectedIcon: AppIcons.historySelected,
        ),
      _NavDest(
        branch: 3,
        label: t.tabBrowse,
        icon: AppIcons.browseOutlined,
        selectedIcon: AppIcons.browseSelected,
        badge: NavBadge.extensionUpdates,
      ),
      _NavDest(
        branch: 4,
        label: t.tabMore,
        icon: AppIcons.moreOutlined,
        selectedIcon: AppIcons.moreSelected,
      ),
    ];
  }
}

class _NavDest {
  const _NavDest({
    required this.branch,
    required this.label,
    required this.icon,
    required this.selectedIcon,
    this.badge,
  });

  /// Index of the `StatefulShellRoute` branch this selects. NOT the
  /// position in the visible list — those diverge as soon as a tab is
  /// hidden.
  final int branch;
  final String label;
  final IconData icon;
  final IconData selectedIcon;

  /// Which count, if any, rides on this destination.
  final NavBadge? badge;
}

class _BottomNavLayout extends StatelessWidget {
  const _BottomNavLayout({
    required this.navigationShell,
    required this.destinations,
    required this.onSelected,
    required this.prefs,
  });

  final StatefulNavigationShell navigationShell;
  final List<_NavDest> destinations;
  final ValueChanged<int> onSelected;
  final NavPreferences prefs;

  @override
  Widget build(BuildContext context) {
    // Content scrolls BEHIND the bar in both styles. For the anchored
    // style that is not just an aesthetic choice: its top corners are
    // rounded, and a rounded corner with nothing passing behind it is
    // two unexplained notches. `extendBody` is what makes the shape
    // read as deliberate.
    //
    // Flutter reports the bar's height (including the safe-area inset it
    // adds) as `MediaQuery.padding.bottom` inside the body, so branch
    // screens keep clearing it with their existing scroll padding — no
    // manual `viewPadding` maths at any call site.
    final nav = _AppBottomNav(
      destinations: destinations,
      currentBranch: navigationShell.currentIndex,
      onSelected: onSelected,
      prefs: prefs,
    );

    return Scaffold(
      extendBody: true,
      body: navigationShell,
      bottomNavigationBar: switch (prefs.style) {
        // Anchored: the bar OWNS the safe-area inset (it paints down to
        // the screen edge and pads its contents up), so no SafeArea
        // wrapper — one would leave a strip of page showing beneath it.
        NavStyle.anchored => nav,
        // Floating: the pill sits above the inset, with gutters.
        NavStyle.floating => SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              0,
              AppSpacing.lg,
              AppSpacing.md,
            ),
            child: nav,
          ),
        ),
      },
    );
  }
}

/// The bottom bar: equal-width slots in one of two containers.
///
/// The two styles differ ONLY in the container — gutters, corner radius,
/// which way the shadow falls, and whether the safe-area inset is inside
/// or outside. Every tile below is identical between them, which is the
/// whole reason offering both is cheap rather than twice the work.
class _AppBottomNav extends StatelessWidget {
  const _AppBottomNav({
    required this.destinations,
    required this.currentBranch,
    required this.onSelected,
    required this.prefs,
  });

  final List<_NavDest> destinations;
  final int currentBranch;
  final ValueChanged<int> onSelected;
  final NavPreferences prefs;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final anchored = prefs.style == NavStyle.anchored;

    final radius = anchored
        // `bottomSheet`, not a new number: this IS a surface attached to
        // an edge, and the app already owns that shape.
        ? const BorderRadius.vertical(
            top: Radius.circular(AppRadius.bottomSheet),
          )
        : BorderRadius.circular(AppRadius.nav);

    final row = Row(
      children: [
        for (final d in destinations)
          Expanded(
            child: _NavTile(
              destination: d,
              selected: d.branch == currentBranch,
              labels: prefs.labels,
              onTap: () {
                if (d.branch != currentBranch) HapticFeedback.lightImpact();
                onSelected(d.branch);
              },
            ),
          ),
      ],
    );

    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: radius,
        border: anchored
            // A single hairline along the top edge only — the other
            // three sides are against the screen.
            ? Border(top: BorderSide(color: scheme.outlineVariant, width: 0.6))
            : Border.all(color: scheme.outlineVariant, width: 0.6),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.5 : 0.09),
            blurRadius: anchored ? 20 : 28,
            spreadRadius: anchored ? -10 : -6,
            // Anchored lifts UPWARD off the content; floating casts down.
            offset: Offset(0, anchored ? -6 : 12),
          ),
        ],
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          6,
          anchored ? 10 : 6,
          6,
          // The anchored bar swallows the gesture inset itself.
          (anchored ? 10 : 6) + (anchored ? _safeBottom(context) : 0),
        ),
        child: row,
      ),
    );
  }

  static double _safeBottom(BuildContext context) =>
      MediaQuery.viewPaddingOf(context).bottom;
}

/// One destination. Fixed width (its parent `Expanded` decides), so
/// selecting it never moves any sibling.
class _NavTile extends ConsumerWidget {
  const _NavTile({
    required this.destination,
    required this.selected,
    required this.labels,
    required this.onTap,
  });

  final _NavDest destination;
  final bool selected;
  final NavLabels labels;
  final VoidCallback onTap;

  static const Duration _duration = Duration(milliseconds: 260);
  static const Curve _curve = Curves.easeOutCubic;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final text = Theme.of(context).textTheme;
    final count = destination.badge == null
        ? 0
        : watchNavBadgeCount(ref, destination.badge!);

    // Labels-off still needs the name spoken, and a bare glyph needs it
    // even more than a labelled one.
    final showLabel =
        labels == NavLabels.all ||
        (labels == NavLabels.selectedOnly && selected);

    // Clamp only the nav's own type. The bar is fixed-height chrome, and
    // unbounded scaling overflowed it by ~43px at 2.0x; body copy
    // elsewhere still scales freely.
    final scale = MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, 1.3);

    return Semantics(
      selected: selected,
      button: true,
      label: destination.label,
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0, end: selected ? 1 : 0),
        duration: _duration,
        curve: _curve,
        builder: (context, t, _) {
          final color = Color.lerp(
            scheme.onSurfaceVariant,
            scheme.onPrimaryContainer,
            t,
          )!;
          return InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(AppRadius.card),
            splashFactory: NoSplash.splashFactory,
            highlightColor: Colors.transparent,
            hoverColor: scheme.primary.withValues(alpha: 0.06),
            child: Padding(
              // 8 + 26 (puck) + label row keeps the tile at or above the
              // 48dp Android / 44pt iOS minimum in every label mode —
              // icon-only included, which is the tight one.
              padding: EdgeInsets.symmetric(vertical: showLabel ? 7 : 13),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      // The travelling pill. Sized in logical pixels
                      // rather than wrapping the icon, so it is the same
                      // width under every locale — a pill that resized
                      // per glyph would reintroduce the wobble this
                      // redesign removed.
                      //
                      // The selected one LIFTS. The box keeps a constant
                      // 56x32 so the row's height never changes; only a
                      // transform and a shadow vary, which is what lets
                      // the active destination sit visibly higher than
                      // its neighbours without moving any of them.
                      Transform.translate(
                        offset: Offset(0, -3 * t),
                        child: Container(
                          width: 56,
                          height: 32,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: scheme.primaryContainer.withValues(alpha: t),
                            borderRadius: BorderRadius.circular(99),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(
                                  alpha: (isDark ? 0.45 : 0.14) * t,
                                ),
                                blurRadius: 10 * t,
                                offset: Offset(0, 4 * t),
                              ),
                            ],
                          ),
                          child: _AnimatedNavIcon(
                            outlined: destination.icon,
                            filled: destination.selectedIcon,
                            color: color,
                            t: t,
                          ),
                        ),
                      ),
                      if (count > 0)
                        PositionedDirectional(
                          top: -2,
                          end: 2,
                          child: NavBadgeDot(count: count),
                        ),
                    ],
                  ),
                  if (showLabel) ...[
                    const SizedBox(height: 3),
                    Text(
                      destination.label,
                      maxLines: 1,
                      softWrap: false,
                      // Ellipsis, not fade: a truncated label is a
                      // deliberate cut the user can read as one, where a
                      // faded edge reads as a rendering glitch.
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      textScaler: TextScaler.linear(scale),
                      style: text.labelSmall?.copyWith(
                        color: color,
                        fontWeight: selected
                            ? FontWeight.w700
                            : FontWeight.w500,
                        letterSpacing: -0.1,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _RailLayout extends StatelessWidget {
  const _RailLayout({
    required this.navigationShell,
    required this.destinations,
    required this.onSelected,
    required this.wide,
    required this.prefs,
  });

  final StatefulNavigationShell navigationShell;
  final List<_NavDest> destinations;
  final ValueChanged<int> onSelected;

  /// > 840 dp — room for labels beside the icons rather than under them.
  final bool wide;
  final NavPreferences prefs;

  /// The label preference, in the rail's own vocabulary.
  ///
  /// The rail ignored the setting entirely: icons-only below 840 dp and
  /// labels-always above it, whatever the user picked. It is the same
  /// preference on the same app — a tablet is not a reason to overrule
  /// it.
  ///
  /// `extended` is only used for "all", because the extended rail always
  /// draws every label — asking for it while the user wants labels on
  /// the SELECTED tab only would be the same bug in the other
  /// direction. NavigationRail also asserts that an extended rail has no
  /// labelType, which is why these two are chosen together.
  bool get _extended => wide && prefs.labels == NavLabels.all;

  NavigationRailLabelType? get _labelType => _extended
      ? null
      : switch (prefs.labels) {
          NavLabels.all => NavigationRailLabelType.all,
          NavLabels.selectedOnly => NavigationRailLabelType.selected,
          NavLabels.none => NavigationRailLabelType.none,
        };

  int? get _selectedIndex {
    for (var i = 0; i < destinations.length; i++) {
      if (destinations[i].branch == navigationShell.currentIndex) return i;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Row(
        children: [
          NavigationRail(
            // The rail indexes its own visible list, while the shell
            // indexes branches — and they diverge the moment a tab is
            // hidden. `null` when the current branch has no visible
            // destination (you can reach a hidden tab from More), which
            // the rail renders as nothing selected.
            selectedIndex: _selectedIndex,
            onDestinationSelected: (i) => onSelected(destinations[i].branch),
            extended: _extended,
            labelType: _labelType,
            destinations: [
              for (final d in destinations)
                NavigationRailDestination(
                  // Badged on BOTH layouts. The counts were added to
                  // `_NavTile` only, so a tablet showed no unread count
                  // and no pending-extension count at all — the feature
                  // simply did not exist above 600 dp.
                  icon: _RailNavIcon(destination: d, icon: d.icon),
                  selectedIcon: _RailNavIcon(
                    destination: d,
                    icon: d.selectedIcon,
                  ),
                  label: Text(d.label),
                ),
            ],
          ),
          const VerticalDivider(width: 1),
          Expanded(child: navigationShell),
        ],
      ),
    );
  }
}

/// A rail icon carrying the same count blob the bottom nav shows.
class _RailNavIcon extends ConsumerWidget {
  const _RailNavIcon({required this.destination, required this.icon});

  final _NavDest destination;
  final IconData icon;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final count = destination.badge == null
        ? 0
        : watchNavBadgeCount(ref, destination.badge!);
    if (count == 0) return Icon(icon);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Icon(icon),
        // Outside the glyph's box on the trailing side, so it reads the
        // same way in RTL as in LTR.
        PositionedDirectional(
          end: -8,
          top: -6,
          child: NavBadgeDot(count: count),
        ),
      ],
    );
  }
}

/// Nav icon that morphs between outlined and filled glyphs as the
/// selection tween advances.
///
/// Three things happen at once on the same `t`:
///   - **Cross-fade**: the outlined glyph fades out (`1 - t`) while
///     the filled glyph fades in (`t`).  Two `Icon`s in a Stack.
///   - **Lift**: a Y-translate of `-2 * t` raises the icon two
///     pixels into the pill — adds verticality so the change reads
///     even if the user isn't looking directly at the colour.
///   - **Scale hump**: `1 + 0.10 * sin(t * π)` peaks at `t = 0.5`
///     and returns to 1.0 at both endpoints, so the icon momentarily
///     "pops" mid-transition without overshooting at rest.
class _AnimatedNavIcon extends StatelessWidget {
  const _AnimatedNavIcon({
    required this.outlined,
    required this.filled,
    required this.color,
    required this.t,
  });

  final IconData outlined;
  final IconData filled;
  final Color color;
  final double t;

  @override
  Widget build(BuildContext context) {
    // Sine hump — symmetric mid-transition pop.
    final scale = 1.0 + 0.10 * math.sin(t * math.pi);
    final lift = -2.0 * t;
    return Transform.translate(
      offset: Offset(0, lift),
      child: Transform.scale(
        scale: scale,
        child: SizedBox(
          width: 22,
          height: 22,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Opacity(
                opacity: 1 - t,
                child: Icon(outlined, color: color, size: 22),
              ),
              Opacity(
                opacity: t,
                child: Icon(filled, color: color, size: 22),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
