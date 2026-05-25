// App router. Defines the 5 top-level shell branches per
// ARCHITECTURE.md §16.4. The shell scaffold (responsive — NavigationBar
// on narrow widths, NavigationRail on wider ones) lives in
// `widgets/adaptive_shell_scaffold.dart`.

import 'package:go_router/go_router.dart';

import '../../features/browse/ui/browse_screen.dart';
import '../../features/browse/ui/source_detail_screen.dart';
import '../../features/history/ui/history_screen.dart';
import '../../features/library/ui/library_screen.dart';
import '../../features/library/ui/settings_categories_screen.dart';
import '../../features/more/ui/about_screen.dart';
import '../../features/more/ui/more_screen.dart';
import '../../features/novel_details/ui/novel_details_screen.dart';
import '../../features/reader/ui/reader_screen.dart';
import '../../features/settings/ui/settings_appearance_screen.dart';
import '../../features/settings/ui/settings_content_screen.dart';
import '../../features/settings/ui/settings_reader_screen.dart';
import '../../features/settings/ui/settings_screen.dart';
import '../../features/updates/ui/updates_screen.dart';
import '../../widgets/adaptive_shell_scaffold.dart';

GoRouter createAppRouter() {
  return GoRouter(
    initialLocation: '/library',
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
              GoRoute(
                path: '/browse',
                builder: (_, _) => const BrowseScreen(),
                routes: [
                  GoRoute(
                    path: 'source/:pluginId',
                    builder: (_, state) => SourceDetailScreen(
                      pluginId: state.pathParameters['pluginId']!,
                    ),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/more',
                builder: (_, _) => const MoreScreen(),
                routes: [
                  GoRoute(
                    path: 'settings',
                    builder: (_, _) => const SettingsScreen(),
                    routes: [
                      GoRoute(
                        path: 'appearance',
                        builder: (_, _) => const SettingsAppearanceScreen(),
                      ),
                      GoRoute(
                        path: 'content',
                        builder: (_, _) => const SettingsContentScreen(),
                      ),
                      GoRoute(
                        path: 'reader',
                        builder: (_, _) => const SettingsReaderScreen(),
                      ),
                      GoRoute(
                        path: 'categories',
                        builder: (_, _) => const SettingsCategoriesScreen(),
                      ),
                    ],
                  ),
                  GoRoute(
                    path: 'about',
                    builder: (_, _) => const AboutScreen(),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
      // Full-screen routes outside the shell (ARCHITECTURE.md §16.5).
      GoRoute(
        path: '/novel/:novelId',
        builder: (_, state) => NovelDetailsScreen(
          novelId: int.parse(state.pathParameters['novelId']!),
        ),
      ),
      GoRoute(
        path: '/reader/:chapterId',
        builder: (_, state) => ReaderScreen(
          chapterId: int.parse(state.pathParameters['chapterId']!),
        ),
      ),
    ],
  );
}
