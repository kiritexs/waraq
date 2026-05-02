// AdaptiveShellScaffold — responsive nav scaffold.
// See ARCHITECTURE.md §16.2 for the breakpoint contract.
//
//   < 600 dp        : NavigationBar (bottom)
//   600 – 840 dp    : NavigationRail collapsed (icons only)
//   > 840 dp        : NavigationRail extended (icons + labels)
//
// User-toggle (Phase 1.7 deferred to a later iteration when we have
// `app_settings.nav_rail_extended` persisted) — for now the rail follows
// width purely.

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../l10n/generated/app_localizations.dart';

class AdaptiveShellScaffold extends StatelessWidget {
  const AdaptiveShellScaffold({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final destinations = _buildDestinations(context);

    if (width < 600) {
      return _BottomNavLayout(
        navigationShell: navigationShell,
        destinations: destinations,
        onSelected: _onDestinationSelected,
      );
    }

    return _RailLayout(
      navigationShell: navigationShell,
      destinations: destinations,
      onSelected: _onDestinationSelected,
      extended: width > 840,
    );
  }

  void _onDestinationSelected(int index) {
    navigationShell.goBranch(
      index,
      // Tap the active tab again → pop to the branch's initial location.
      initialLocation: index == navigationShell.currentIndex,
    );
  }

  static List<_NavDest> _buildDestinations(BuildContext context) {
    final t = AppLocalizations.of(context);
    return [
      _NavDest(
        label: t.tabLibrary,
        icon: Icons.bookmarks_outlined,
        selectedIcon: Icons.bookmarks,
      ),
      _NavDest(
        label: t.tabUpdates,
        icon: Icons.new_releases_outlined,
        selectedIcon: Icons.new_releases,
      ),
      _NavDest(
        label: t.tabHistory,
        icon: Icons.history_outlined,
        selectedIcon: Icons.history,
      ),
      _NavDest(
        label: t.tabBrowse,
        icon: Icons.explore_outlined,
        selectedIcon: Icons.explore,
      ),
      _NavDest(
        label: t.tabMore,
        icon: Icons.more_horiz_outlined,
        selectedIcon: Icons.more_horiz,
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
    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: NavigationBar(
        selectedIndex: navigationShell.currentIndex,
        onDestinationSelected: onSelected,
        destinations: [
          for (final d in destinations)
            NavigationDestination(
              icon: Icon(d.icon),
              selectedIcon: Icon(d.selectedIcon),
              label: d.label,
            ),
        ],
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
