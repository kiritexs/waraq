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

import 'dart:async';
import 'dart:math' as math;

import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart' show HapticFeedback, SystemNavigator;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/settings/app_settings_service.dart';
import '../core/settings/nav_preferences.dart';
import '../core/theme/spacing.dart';
import '../core/theme/theme_tokens.dart';
import '../core/utils/logger.dart';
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

  /// The Updates branch (Library, Updates, History, Browse, More).
  static const int _updatesBranch = 1;

  @override
  void initState() {
    super.initState();
    if (_shell.currentIndex == _updatesBranch) _markUpdatesSeen();
  }

  /// Entering OR leaving Updates marks what it shows as seen — Mihon
  /// resets its badge both ways, so chapters that arrive while the user
  /// is looking at the list do not come back as "unseen" afterwards.
  /// Here rather than in the screen: a shell branch stays mounted when the
  /// user switches tabs, so the screen never learns it was left.
  @override
  void didUpdateWidget(covariant AdaptiveShellScaffold oldWidget) {
    super.didUpdateWidget(oldWidget);
    final from = oldWidget.navigationShell.currentIndex;
    final to = _shell.currentIndex;
    if (from != to && (from == _updatesBranch || to == _updatesBranch)) {
      _markUpdatesSeen();
    }
  }

  void _markUpdatesSeen() {
    unawaited(
      ref.read(appSettingsServiceProvider).markUpdatesSeen().catchError((
        Object e,
      ) {
        log.w('[updates] could not mark updates seen: $e');
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final prefs = ref.watch(navPreferencesProvider);
    final destinations = _buildDestinations(
      context,
      prefs,
      currentBranch: _shell.currentIndex,
    );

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
    NavPreferences prefs, {
    required int currentBranch,
  }) {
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
          // Not on the tab you are looking at: what is new there is on
          // screen.
          badge: currentBranch == _updatesBranch
              ? null
              : NavBadge.updates,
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
      // Named so tests can scope to the bar: destination labels also
      // appear in each screen's AppBar, and an unscoped finder matches
      // both.
      key: appBottomNavKey,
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

/// Identifies the bottom bar for tests.
const Key appBottomNavKey = Key('appBottomNav');

/// The bottom bar: equal-width slots in one of two containers.
///
/// The two styles differ ONLY in the container — gutters, corner radius,
/// which way the shadow falls, and whether the safe-area inset is inside
/// or outside. Every tile below is identical between them, which is the
/// whole reason offering both is cheap rather than twice the work.
class _AppBottomNav extends StatelessWidget {
  const _AppBottomNav({
    super.key,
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
        // A TRUE capsule, not `AppRadius.nav`. 28 on a ~60 dp bar leaves
        // a short straight run at each end, which is what made the pill
        // read as "a rounded rectangle" rather than the continuous
        // rounded ends an iOS floating bar has. Half the height can
        // never be over-rounded.
        : BorderRadius.circular(999);

    Widget tileFor(_NavDest d) => _NavTile(
      destination: d,
      selected: d.branch == currentBranch,
      labels: prefs.labels,
      onTap: () {
        if (d.branch != currentBranch) HapticFeedback.lightImpact();
        onSelected(d.branch);
      },
    );

    // Equal slots for the stacked modes, so selecting a tab never moves
    // its neighbours. `beside` is the exception ON PURPOSE: the active
    // pill has to grow to fit its label, and that growth is the effect —
    // fixed slots would either clip the label or reserve its width on
    // every tab, which is the same as showing them all.
    final row = prefs.labels.isBeside
        // SELF-SIZING tiles, spaced evenly. Not `Expanded` (equal slots
        // force the collapsed glyphs to hog width the label needs) and
        // not `Flexible` (loose, so everything packs to the leading
        // edge). Each tile is exactly as wide as its content and
        // `spaceEvenly` distributes what is left — which is how this bar
        // worked before the fixed-slot rewrite, and it was right.
        ? LayoutBuilder(
            builder: (context, constraints) {
              // Self-sizing tiles cannot be told to shrink, so the label
              // has to be given a width it is allowed to reach. Derived
              // from the bar rather than guessed: with five tabs at
              // 360 dp a fixed cap overflowed by under a pixel, which is
              // invisible in a screenshot and still an error.
              // MUST match the enforced minimum touch width in
              // `_BesideBody`, not the pill's drawn width. It said 46
              // while the target was widened to 48, so the budget
              // over-promised by 2 dp per collapsed tab and the row
              // overflowed by exactly the difference.
              const collapsed = 48.0;
              const chrome = 62.0; // the selected pill minus its label
              final budget =
                  constraints.maxWidth -
                  (destinations.length - 1) * collapsed -
                  chrome;
              return Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  for (final d in destinations)
                    _NavTile(
                      destination: d,
                      selected: d.branch == currentBranch,
                      labels: prefs.labels,
                      maxLabelWidth: budget.clamp(0.0, 104.0),
                      onTap: () {
                        if (d.branch != currentBranch) {
                          HapticFeedback.lightImpact();
                        }
                        onSelected(d.branch);
                      },
                    ),
                ],
              );
            },
          )
        : Row(
            children: [
              for (final d in destinations) Expanded(child: tileFor(d)),
            ],
          );

    final content = Padding(
      padding: EdgeInsets.fromLTRB(
        6,
        anchored ? 10 : 6,
        6,
        // The anchored bar swallows the gesture inset itself.
        (anchored ? 10 : 6) + (anchored ? _safeBottom(context) : 0),
      ),
      child: row,
    );

    final decorated = DecoratedBox(
      decoration: BoxDecoration(
        // TRANSLUCENT when floating. The body already scrolls behind the
        // bar (`extendBody`), and letting that show through the blur is
        // the single thing that most makes a floating bar read as iOS
        // rather than as a card parked at the bottom. Opaque elsewhere:
        // the anchored bar has the screen edge behind it, not content.
        color: anchored
            ? scheme.surfaceContainerHigh
            : scheme.surfaceContainerHigh.withValues(
                alpha: isDark ? 0.72 : 0.78,
              ),
        borderRadius: radius,
        border: anchored
            // A single hairline along the top edge only — the other
            // three sides are against the screen.
            ? Border(top: BorderSide(color: scheme.outlineVariant, width: 0.6))
            // Glass reads as an edge catching light, so the stroke is
            // brighter than the flat outline and thinner.
            : Border.all(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.10)
                    : Colors.white.withValues(alpha: 0.55),
                width: 0.8,
              ),
        boxShadow: [
          BoxShadow(
            // Wider and softer when floating: a small tight shadow reads
            // as a drop shadow on a card, a large diffuse one reads as
            // an object hovering above the page.
            color: Colors.black.withValues(
              alpha: isDark
                  ? (anchored ? 0.5 : 0.42)
                  : (anchored ? 0.09 : 0.13),
            ),
            blurRadius: anchored ? 20 : 34,
            spreadRadius: anchored ? -10 : -8,
            // Anchored lifts UPWARD off the content; floating casts down.
            offset: Offset(0, anchored ? -6 : 14),
          ),
        ],
      ),
      child: content,
    );

    if (anchored) return decorated;

    // The blur itself. Clipped to the capsule so it cannot bleed past
    // the corners, and applied only for the floating style — a backdrop
    // filter over the full-width anchored bar costs a full-screen
    // texture read per frame for an effect nothing would show through.
    return ClipRRect(
      borderRadius: radius,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
        child: decorated,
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
    this.maxLabelWidth = 104,
  });

  final _NavDest destination;
  final bool selected;
  final NavLabels labels;
  final VoidCallback onTap;

  /// How wide the `beside` label may grow — see the LayoutBuilder above.
  final double maxLabelWidth;

  /// ONE duration for both directions, deliberately.
  ///
  /// A shorter exit was tried and is wrong here: the tiles size
  /// themselves, so the row's total width is only constant while the
  /// tab closing and the tab opening move on the same clock. Run them at
  /// different speeds and the total dips mid-transition, `spaceEvenly`
  /// redistributes the difference, and every OTHER tab drifts and comes
  /// back.
  static const Duration _duration = Duration(milliseconds: 280);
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
    final beside = labels.isBeside;
    final showLabel =
        labels.namesEveryTab ||
        ((labels == NavLabels.selectedOnly || beside) && selected);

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
          // TWO colours, because the label is INSIDE the pill in
          // `beside` and outside it when stacked. One shared colour
          // would paint an `onPrimary` label onto the bar itself — white
          // text on a pale surface.
          // ONE colour again. iOS tints the glyph and the label with
          // the app's accent and leaves the background neutral, so both
          // sit on the same quiet lozenge and there is no longer an
          // `onPrimary` case to keep separate.
          final color = Color.lerp(scheme.onSurfaceVariant, scheme.primary, t)!;
          return InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(AppRadius.card),
            splashFactory: NoSplash.splashFactory,
            highlightColor: Colors.transparent,
            hoverColor: scheme.primary.withValues(alpha: 0.06),
            child: beside
                ? _BesideBody(
                    label: destination.label,
                    showLabel: showLabel,
                    color: color,
                    scale: scale,
                    t: t,
                    count: count,
                    maxLabelWidth: maxLabelWidth,
                    selected: selected,
                    icon: _AnimatedNavIcon(
                      outlined: destination.icon,
                      filled: destination.selectedIcon,
                      color: color,
                      t: t,
                    ),
                  )
                : Padding(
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
                              offset: Offset(0, -4 * t),
                              child: Container(
                                width: 58,
                                height: 34,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  // A quiet neutral lozenge. Filling this
                                  // with the saturated accent was the wrong
                                  // read of "make it iOS": iOS puts the tint
                                  // on the GLYPH and keeps the background
                                  // neutral, so a solid indigo pill made the
                                  // bar louder rather than more familiar.
                                  color: scheme.onSurface.withValues(
                                    alpha: (isDark ? 0.14 : 0.07) * t,
                                  ),
                                  borderRadius: BorderRadius.circular(99),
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
          // A rail already places its label beside the icon when
          // extended, so "beside" and "selected only" mean the same
          // thing here — both name exactly the active destination.
          NavLabels.selectedOnly ||
          NavLabels.besideSelected => NavigationRailLabelType.selected,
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

/// The `beside` tile: a capsule that grows to admit its label.
///
/// iOS puts the tint on the GLYPH and, since iOS 26, a quiet neutral
/// lozenge behind the selected item — the accent names what is active,
/// the background only locates it. An earlier pass here filled the pill
/// with the app's saturated indigo, which is a Material idiom: it made
/// the bar louder, not more familiar.
///
/// The label's width is revealed with `ClipRect` + `Align(widthFactor)`
/// on the SAME tween as the colour and the fill, so one value drives
/// every part of the transition. `AnimatedSize` was doing this before
/// and could not stay in step with the rest.
class _BesideBody extends StatelessWidget {
  const _BesideBody({
    required this.icon,
    required this.label,
    required this.showLabel,
    required this.color,
    required this.scale,
    required this.t,
    required this.count,
    required this.maxLabelWidth,
    required this.selected,
  });

  final Widget icon;
  final String label;
  final bool showLabel;
  final Color color;
  final double scale;

  /// Selection tween, 0..1 — shared with the icon morph, so the fill,
  /// the tint and the label reveal can never disagree.
  final double t;
  final int count;
  final double maxLabelWidth;

  /// Which direction this tile is travelling. The reveal is not
  /// symmetric — see [build].
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final text = Theme.of(context).textTheme;
    // How far the label has opened. Zero unless this mode names the
    // selected tab, so `none` collapses to a plain glyph.
    final reveal = showLabel ? t : 0.0;

    // STAGGERED against the width, not locked to it.
    //
    // Fading the text on the same value that opens the space means the
    // midpoint of the animation is a half-transparent word that is also
    // half-clipped — two blurry things happening at once, which reads as
    // a smear rather than as motion. The wipe makes room first; the text
    // arrives over the last two thirds, by which point there is somewhere
    // for it to be.
    //
    // Collapsing is the same curve run backwards, so the label is gone
    // before the space closes — the alternative is text sliding under a
    // clip edge, which looks like a glitch.
    // The word SLIDES OUT FROM BEHIND THE ICON. It is not typed, and it
    // does not pop into a space that opened for it.
    //
    // This follows `google_nav_bar`, the Flutter implementation of the
    // Google Bottom Bar concept this pattern comes from — neither
    // Material nor iOS ships an expanding pill, so that is where the
    // idiom is actually worked out.
    //
    // Two earlier attempts were wrong in opposite directions. Clipping
    // from the LEADING edge spells the word out a letter at a time.
    // Splitting width and fade into non-overlapping phases avoids that
    // but grows an empty capsule and then pops text into it — two
    // events where there should be one gesture.
    //
    // The fix is the clip's ALIGNMENT. Anchored to the trailing edge,
    // the text is laid out whole and its right edge tracks the opening
    // clip, so the word travels out from under the glyph as one object
    // while its leading letters are uncovered.
    //
    // The fade is then very late and very steep — `easeInExpo` is ~0.25
    // at four-fifths open — so the part of the slide where letters are
    // still half-covered happens below the threshold of being read.
    // `google_nav_bar` uses `pow(value, 13)` for the same reason.
    final textIn = Curves.easeInExpo.transform(reveal);

    // The TARGET is 48 dp; the lozenge is not.
    //
    // Collapsed tiles measured 46x40 — under Android's 48 dp and iOS's
    // 44 pt minimum in BOTH directions, so four of the five tabs were
    // harder to hit than they looked. This opens the area around the
    // pill without changing the pill, which is what the guideline is
    // actually about.
    return ConstrainedBox(
      constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          Container(
            padding: EdgeInsets.symmetric(
              horizontal: 12 + 4 * reveal,
              vertical: 9,
            ),
            decoration: BoxDecoration(
              // A quiet neutral, not the accent. No shadow and no lift:
              // the fill plus the tinted glyph is the whole signal, and
              // anything more turned a tab bar into a control panel.
              color: scheme.onSurface.withValues(
                alpha: (isDark ? 0.14 : 0.07) * t,
              ),
              borderRadius: BorderRadius.circular(99),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                icon,
                // Width-clipped reveal: the child's allocated width grows
                // 0 -> natural with `t`, so neighbours slide rather than
                // jump, and nothing is laid out twice.
                ClipRect(
                  child: Align(
                    // TRAILING edge — this is the whole trick. See above.
                    alignment: AlignmentDirectional.centerEnd,
                    widthFactor: reveal,
                    // REQUIRED. An Align with a widthFactor and no
                    // heightFactor takes all the height its constraints
                    // allow — in a bottom bar that is the whole screen, so
                    // the tile grew to 776 dp and its radius-99 background
                    // became a full-height capsule. The bar looked like it
                    // had swallowed the page, and the "hover" looked like
                    // a stadium. The original tile carried this line; it
                    // was dropped when this was rewritten.
                    heightFactor: 1,
                    child: Padding(
                      padding: EdgeInsetsDirectional.only(start: 8 * reveal),
                      // The tile already carries this name in its own
                      // Semantics. Without excluding it here the label is
                      // announced twice — and for an unselected tab the
                      // second one is text clipped to zero width that
                      // nobody can see.
                      child: ExcludeSemantics(
                        child: ConstrainedBox(
                          // Bounded so a long name in any locale cannot
                          // push the row past the bar's width.
                          constraints: BoxConstraints(maxWidth: maxLabelWidth),
                          child: Text(
                            label,
                            maxLines: 1,
                            softWrap: false,
                            overflow: TextOverflow.ellipsis,
                            textScaler: TextScaler.linear(scale),
                            style: text.labelLarge?.copyWith(
                              // Alpha on the COLOUR, not an Opacity
                              // widget: same result, without a saveLayer
                              // on every frame of every tab.
                              color: color.withValues(alpha: textIn),
                              fontWeight: FontWeight.w600,
                              letterSpacing: -0.1,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (count > 0)
            PositionedDirectional(
              top: -2,
              end: -2,
              child: NavBadgeDot(count: count),
            ),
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
