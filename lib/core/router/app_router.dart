// App router. Defines the 5 top-level shell branches per
// ARCHITECTURE.md §16.4. Phase 1.6 ships a static bottom-nav shell so
// routing works end-to-end; Phase 1.7 swaps in `AdaptiveShellScaffold`
// (the responsive shell with NavigationRail support).

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../features/browse/ui/browse_screen.dart';
import '../../features/history/ui/history_screen.dart';
import '../../features/library/ui/library_screen.dart';
import '../../features/more/ui/more_screen.dart';
import '../../features/updates/ui/updates_screen.dart';
import '../../l10n/generated/app_localizations.dart';

GoRouter createAppRouter() {
  return GoRouter(
    initialLocation: '/library',
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            _BootstrapShell(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/library',
                builder: (_, _) => const LibraryScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/updates',
                builder: (_, _) => const UpdatesScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/history',
                builder: (_, _) => const HistoryScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/browse',
                builder: (_, _) => const BrowseScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(path: '/more', builder: (_, _) => const MoreScreen()),
            ],
          ),
        ],
      ),
    ],
  );
}

/// Phase 1.6 temporary shell. Replaced by `AdaptiveShellScaffold` in 1.7.
class _BootstrapShell extends StatelessWidget {
  const _BootstrapShell({required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: NavigationBar(
        selectedIndex: navigationShell.currentIndex,
        onDestinationSelected: navigationShell.goBranch,
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.bookmarks_outlined),
            selectedIcon: const Icon(Icons.bookmarks),
            label: t.tabLibrary,
          ),
          NavigationDestination(
            icon: const Icon(Icons.new_releases_outlined),
            selectedIcon: const Icon(Icons.new_releases),
            label: t.tabUpdates,
          ),
          NavigationDestination(
            icon: const Icon(Icons.history),
            label: t.tabHistory,
          ),
          NavigationDestination(
            icon: const Icon(Icons.explore_outlined),
            selectedIcon: const Icon(Icons.explore),
            label: t.tabBrowse,
          ),
          NavigationDestination(
            icon: const Icon(Icons.more_horiz),
            label: t.tabMore,
          ),
        ],
      ),
    );
  }
}
