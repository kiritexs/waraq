// AdaptiveShellScaffold — responsive nav scaffold.
// See ARCHITECTURE.md §16.2 for the breakpoint contract.
//
//   < 600 dp        : _FloatingBottomNav — custom pill-shaped nav floating
//                     above the body with shadow + rounded corners.
//                     Replaced Material 3's `NavigationBar` 2026-05-18
//                     because the default felt too plain.
//   600 – 840 dp    : NavigationRail collapsed (icons only)
//   > 840 dp        : NavigationRail extended (icons + labels)

import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show HapticFeedback, SystemNavigator;
import 'package:go_router/go_router.dart';

import '../core/theme/spacing.dart';
import '../core/theme/theme_tokens.dart';
import '../l10n/generated/app_localizations.dart';
import 'app_icon.dart';

class AdaptiveShellScaffold extends StatefulWidget {
  const AdaptiveShellScaffold({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  State<AdaptiveShellScaffold> createState() => _AdaptiveShellScaffoldState();
}

class _AdaptiveShellScaffoldState extends State<AdaptiveShellScaffold> {
  // Window in which a second back-press on the Library tab confirms exit.
  static const Duration _kExitWindow = Duration(seconds: 2);

  // Timestamp of the last back-press while on Library. `null` == the
  // exit-prompt is not armed.
  DateTime? _lastBackPress;

  StatefulNavigationShell get _shell => widget.navigationShell;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final destinations = _buildDestinations(context);

    final Widget layout = width < 600
        ? _BottomNavLayout(
            navigationShell: _shell,
            destinations: destinations,
            onSelected: _onDestinationSelected,
          )
        : _RailLayout(
            navigationShell: _shell,
            destinations: destinations,
            onSelected: _onDestinationSelected,
            extended: width > 840,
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

  static List<_NavDest> _buildDestinations(BuildContext context) {
    final t = AppLocalizations.of(context);
    return [
      _NavDest(
        label: t.tabLibrary,
        icon: AppIcons.libraryOutlined,
        selectedIcon: AppIcons.librarySelected,
      ),
      _NavDest(
        label: t.tabUpdates,
        icon: AppIcons.updatesOutlined,
        selectedIcon: AppIcons.updatesSelected,
      ),
      _NavDest(
        label: t.tabHistory,
        icon: AppIcons.historyOutlined,
        selectedIcon: AppIcons.historySelected,
      ),
      _NavDest(
        label: t.tabBrowse,
        icon: AppIcons.browseOutlined,
        selectedIcon: AppIcons.browseSelected,
      ),
      _NavDest(
        label: t.tabMore,
        icon: AppIcons.moreOutlined,
        selectedIcon: AppIcons.moreSelected,
      ),
    ];
  }
}

class _NavDest {
  const _NavDest({
    required this.label,
    required this.icon,
    required this.selectedIcon,
  });
  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

class _BottomNavLayout extends StatelessWidget {
  const _BottomNavLayout({
    required this.navigationShell,
    required this.destinations,
    required this.onSelected,
  });

  final StatefulNavigationShell navigationShell;
  final List<_NavDest> destinations;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    // Floating nav, done the idiomatic way: a TRANSPARENT
    // `bottomNavigationBar` + `extendBody: true`. The body fills the FULL
    // height and content scrolls BEHIND the translucent pill (true floating
    // — no reserved blank strip), while Flutter itself exposes the pill's
    // height (incl. the safe-area inset the pill's own SafeArea adds) as
    // `MediaQuery.padding.bottom` in the body — no manual `viewPaddingOf`
    // math. Branch screens add `MediaQuery.paddingOf(context).bottom` to
    // their scroll padding so the last row still clears the nav.
    return Scaffold(
      extendBody: true,
      body: navigationShell,
      // Transparent slot — the pill draws its own frosted surface, and the
      // side gutters + area below it let the body show through (floating).
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            0,
            AppSpacing.lg,
            AppSpacing.md,
          ),
          child: _FloatingBottomNav(
            destinations: destinations,
            currentIndex: navigationShell.currentIndex,
            onSelected: onSelected,
          ),
        ),
      ),
    );
  }
}

/// Custom pill-shaped bottom nav, Salomon-style.
///
/// Tiles self-size — the selected tile grows to fit `[icon, label]`
/// while the rest stay icon-only. The transition is driven by a single
/// `TweenAnimationBuilder<double>` per tile so the pill background,
/// glyph colour, and label width/opacity all interpolate together on
/// the same curve.  A `lightImpact` haptic fires on every tap so the
/// switch feels tactile.
///
/// The nav bar itself sits inside a `BackdropFilter` blur so content
/// scrolling beneath it bleeds through subtly — gives a "frosted
/// glass" floating panel feel without leaning on cliched glassmorphism.
class _FloatingBottomNav extends StatelessWidget {
  const _FloatingBottomNav({
    required this.destinations,
    required this.currentIndex,
    required this.onSelected,
  });

  final List<_NavDest> destinations;
  final int currentIndex;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.nav),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.55 : 0.08),
            blurRadius: 28,
            spreadRadius: -6,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadius.nav),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
          child: Container(
            // Translucent surface — the BackdropFilter behind gives
            // depth without going full glassmorphism.
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHigh.withValues(alpha: 0.88),
              borderRadius: BorderRadius.circular(AppRadius.nav),
              border: Border.all(color: scheme.outlineVariant, width: 0.6),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                for (var i = 0; i < destinations.length; i++)
                  _FloatingNavTile(
                    destination: destinations[i],
                    selected: i == currentIndex,
                    onTap: () {
                      if (i == currentIndex) return;
                      HapticFeedback.lightImpact();
                      onSelected(i);
                    },
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// One destination tile. Self-sizes: icon-only when inactive, icon +
/// label when active. The entire selected→unselected transition runs
/// off a single 0→1 tween so colour, padding, background alpha, label
/// width-factor and label opacity all advance on the same frame.
class _FloatingNavTile extends StatelessWidget {
  const _FloatingNavTile({
    required this.destination,
    required this.selected,
    required this.onTap,
  });

  final _NavDest destination;
  final bool selected;
  final VoidCallback onTap;

  // Slightly longer than the default 200ms so the width animation has
  // room to breathe.  easeOutCubic decelerates at the end — feels
  // settled rather than springy (no overshoot).
  static const Duration _duration = Duration(milliseconds: 380);
  static const Curve _curve = Curves.easeOutCubic;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final selectedColor = scheme.onPrimaryContainer;
    final unselectedColor = scheme.onSurfaceVariant;
    final text = Theme.of(context).textTheme;
    return Semantics(
      selected: selected,
      button: true,
      label: destination.label,
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0.0, end: selected ? 1.0 : 0.0),
        duration: _duration,
        curve: _curve,
        builder: (context, t, _) {
          final color = Color.lerp(unselectedColor, selectedColor, t)!;
          return Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(99),
              splashFactory: NoSplash.splashFactory,
              highlightColor: Colors.transparent,
              hoverColor: scheme.primaryContainer.withValues(alpha: 0.25),
              child: Container(
                padding: EdgeInsets.symmetric(
                  // Horizontal padding grows with selection so the pill
                  // visibly inflates as the label slides in. Base kept at
                  // 10 (was 12) so the five tiles + the active label fit
                  // the pill without a sub-pixel right overflow on locales
                  // with longer tab names (e.g. Arabic).
                  horizontal: 10 + 4 * t,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: scheme.primaryContainer.withValues(alpha: t),
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _AnimatedNavIcon(
                      outlined: destination.icon,
                      filled: destination.selectedIcon,
                      color: color,
                      t: t,
                    ),
                    // Width-clipped reveal — `widthFactor: t` grows the
                    // child's allocated horizontal space from 0 to its
                    // natural width, opacity fades in over the same `t`.
                    ClipRect(
                      child: Align(
                        alignment: Alignment.centerLeft,
                        widthFactor: t,
                        heightFactor: 1.0,
                        child: Padding(
                          padding: EdgeInsets.only(left: 8 * t),
                          child: Opacity(
                            opacity: t,
                            child: Text(
                              destination.label,
                              style: text.labelLarge?.copyWith(
                                color: color,
                                fontWeight: FontWeight.w600,
                                letterSpacing: -0.1,
                              ),
                              maxLines: 1,
                              softWrap: false,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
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
    required this.extended,
  });

  final StatefulNavigationShell navigationShell;
  final List<_NavDest> destinations;
  final ValueChanged<int> onSelected;
  final bool extended;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Row(
        children: [
          NavigationRail(
            selectedIndex: navigationShell.currentIndex,
            onDestinationSelected: onSelected,
            extended: extended,
            labelType: extended ? null : NavigationRailLabelType.none,
            destinations: [
              for (final d in destinations)
                NavigationRailDestination(
                  icon: Icon(d.icon),
                  selectedIcon: Icon(d.selectedIcon),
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
