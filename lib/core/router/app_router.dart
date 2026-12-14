// Copyright (c) 2026 Kiritex. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Waraq-Source-Available
// Licence: https://github.com/kiritexs/waraq/blob/main/LICENSE

// App router. Defines the 5 top-level shell branches. The shell scaffold
// (responsive — NavigationBar on narrow widths, NavigationRail on wider
// ones) lives in `widgets/adaptive_shell_scaffold.dart`.

import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../notifications/notification_routes.dart';
import '../../features/browse/ui/browse_screen.dart';
import '../../features/browse/ui/source_detail_screen.dart';
import '../../features/downloads/ui/downloads_queue_screen.dart';
import '../../features/history/ui/history_screen.dart';
import '../../features/library/ui/library_screen.dart';
import '../../features/migrate/data/migrate_providers.dart';
import '../../features/migrate/ui/migrate_run_screen.dart';
import '../../features/migrate/ui/migrate_source_screen.dart';
import '../../features/more/ui/about_screen.dart';
import '../../features/more/ui/more_screen.dart';
import '../../features/local_source/ui/local_source_screen.dart';
import '../../features/stats/ui/stats_screen.dart';
import '../../features/upcoming/ui/upcoming_screen.dart';
import '../../features/updates/ui/update_errors_screen.dart';
import '../../features/novel_details/ui/novel_details_screen.dart';
import '../../features/reader/ui/reader_screen.dart';
import '../../features/search/ui/global_search_screen.dart';
import '../../features/settings/ui/settings_screen.dart';
import '../../features/updates/ui/updates_screen.dart';
import '../../widgets/adaptive_shell_scaffold.dart';
import '../../widgets/route_error_screen.dart';

GoRouter createAppRouter() {
  return GoRouter(
    initialLocation: '/library',
    // Graceful fallback for genuinely-unmatched paths.
    errorBuilder: (_, state) => RouteErrorScreen(message: state.uri.toString()),
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            AdaptiveShellScaffold(navigationShell: navigationShell),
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
              GoRoute(path: '/browse', builder: (_, _) => const BrowseScreen()),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(path: '/more', builder: (_, _) => const MoreScreen()),
            ],
          ),
        ],
      ),
      // Full-screen routes outside the shell.
      // Settings + About + Downloads live here intentionally so the
      // bottom nav is hidden while the user is configuring the app —
      // the AppBar back arrow is the only exit. Matches the "focused
      // configuration mode" pattern used by iOS Settings, Mihon, etc.
      // Every settings route renders SettingsScreen with its section: one
      // page on a narrow window, list + page side by side on a wide one.
      GoRoute(
        path: '/more/settings',
        builder: (_, _) => const SettingsScreen(),
        routes: [
          GoRoute(
            path: 'appearance',
            builder: (_, _) => const SettingsScreen(section: 'appearance'),
          ),
          GoRoute(
            path: 'content',
            builder: (_, _) => const SettingsScreen(section: 'content'),
          ),
          GoRoute(
            path: 'reader',
            builder: (_, _) => const SettingsScreen(section: 'reader'),
          ),
          GoRoute(
            path: 'categories',
            builder: (_, _) => const SettingsScreen(section: 'categories'),
          ),
          GoRoute(
            path: 'security',
            builder: (_, _) => const SettingsScreen(section: 'security'),
          ),
          GoRoute(
            path: 'advanced',
            builder: (_, _) => const SettingsScreen(section: 'advanced'),
          ),
          GoRoute(
            path: 'backup',
            builder: (_, _) => const SettingsScreen(section: 'backup'),
          ),
          GoRoute(
            path: 'downloads',
            builder: (_, _) => const SettingsScreen(section: 'downloads'),
          ),
          GoRoute(
            path: 'notifications',
            builder: (_, _) => const SettingsScreen(section: 'notifications'),
          ),
          GoRoute(
            path: 'extension-repos',
            builder: (_, _) => const SettingsScreen(section: 'extension-repos'),
          ),
        ],
      ),
      GoRoute(
        path: '/more/upcoming',
        builder: (_, _) => const UpcomingScreen(),
      ),
      // What the last library update could not check — from the Updates
      // banner and the failure notification.
      GoRoute(
        path: kUpdateErrorsRoute,
        builder: (_, _) => const UpdateErrorsScreen(),
      ),
      GoRoute(path: '/more/stats', builder: (_, _) => const StatsScreen()),
      GoRoute(path: '/more/about', builder: (_, _) => const AboutScreen()),
      GoRoute(
        path: '/more/downloads',
        builder: (_, _) => const DownloadsQueueScreen(),
      ),
      // Source Detail (Extensions browse) lives outside the shell so
      // the bottom nav is hidden while the user is browsing inside a
      // source — focused experience with a back arrow exit. Same
      // convention as Novel Details + Reader + Settings.
      GoRoute(
        path: '/browse/local',
        builder: (_, _) => const LocalSourceScreen(),
      ),
      GoRoute(
        path: '/browse/source/:pluginId',
        builder: (_, state) => SourceDetailScreen(
          pluginId: state.pathParameters['pluginId']!,
          initialQuery: state.uri.queryParameters['q'],
        ),
      ),
      // Migrate flow — outside the shell so the bottom
      // nav is hidden through source-select → match preview → run.
      GoRoute(
        path: '/browse/migrate/source/:pluginId',
        builder: (_, state) =>
            MigrateSourceScreen(pluginId: state.pathParameters['pluginId']!),
      ),
      GoRoute(
        path: '/browse/migrate/run',
        builder: (_, state) {
          final req = state.extra;
          if (req is! MigrateRequest) {
            return RouteErrorScreen(message: state.uri.toString());
          }
          return MigrateRunScreen(request: req);
        },
      ),
      // Global search across all sources — reached from Browse's search
      // icon and by tapping a novel's title on Novel Details (`?q=<title>`).
      GoRoute(
        path: '/search',
        builder: (_, state) =>
            GlobalSearchScreen(initialQuery: state.uri.queryParameters['q']),
      ),
      GoRoute(
        path: '/novel/:novelId',
        builder: (_, state) {
          final id = int.tryParse(state.pathParameters['novelId'] ?? '');
          if (id == null) {
            return RouteErrorScreen(message: state.uri.toString());
          }
          return NovelDetailsScreen(novelId: id);
        },
      ),
      GoRoute(
        path: '/reader/:chapterId',
        builder: (_, state) {
          final id = int.tryParse(state.pathParameters['chapterId'] ?? '');
          if (id == null) {
            return RouteErrorScreen(message: state.uri.toString());
          }
          // Key by chapter id so prev/next navigation (which uses
          // pushReplacement to the same route pattern) REMOUNTS the
          // ReaderScreen State. Without it the element is reused and the
          // once-per-mount latches (markedAsRead / scroll-restored /
          // history-recorded) leak across chapters — wrong scroll restore,
          // no read/history for the new chapter.
          return ReaderScreen(key: ValueKey(id), chapterId: id);
        },
      ),
    ],
  );
}
