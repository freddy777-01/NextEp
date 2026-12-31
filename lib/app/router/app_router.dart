import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/database/tables/shows_table.dart';
import '../../core/metadata/models/media_models.dart';
import '../../core/widgets/nextep_motion.dart';
import '../../features/calendar/presentation/calendar_screen.dart';
import '../../features/discover/presentation/catalog_feed_screen.dart';
import '../../features/discover/presentation/discover_screen.dart';
import '../../features/discover/presentation/media_detail_screen.dart';
import '../../features/discover/presentation/personalized_feed_screen.dart';
import '../../features/library/presentation/library_screen.dart';
import '../../features/movies/presentation/movies_screen.dart';
import '../../features/profile/presentation/profile_screen.dart';
import '../../features/settings/presentation/about_screen.dart';
import '../../features/shell/presentation/app_shell_screen.dart';
import '../../features/shows/presentation/shows_screen.dart';
import 'app_routes.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  final rootNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'root');
  final shellNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'shell');

  final router = GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: AppRoutes.shows,
    routes: [
      // Outer persistent bottom-nav shell so Shows, Movies, Explore, Calendar,
      // and Profile stay 1 tap away even when browsing deep into Media Details,
      // "More Like This", Catalog Feeds, Library, or About.
      // Fullscreen video playback (TrailerPlayerScreen) pushes on rootNavigatorKey.
      ShellRoute(
        navigatorKey: shellNavigatorKey,
        builder: (context, state, child) {
          return AppShellScreen(
            location: state.uri.path,
            shellNavigatorKey: shellNavigatorKey,
            child: child,
          );
        },
        routes: [
          StatefulShellRoute(
            parentNavigatorKey: shellNavigatorKey,
            builder: (context, state, navigationShell) => navigationShell,
            navigatorContainerBuilder: (context, navigationShell, children) {
              return AnimatedBranchStack(
                currentIndex: navigationShell.currentIndex,
                children: children,
              );
            },
            branches: [
              StatefulShellBranch(
                routes: [
                  GoRoute(
                    path: AppRoutes.shows,
                    name: 'shows',
                    builder: (context, state) => const ShowsScreen(),
                  ),
                ],
              ),
              StatefulShellBranch(
                routes: [
                  GoRoute(
                    path: AppRoutes.movies,
                    name: 'movies',
                    builder: (context, state) => const MoviesScreen(),
                  ),
                ],
              ),
              StatefulShellBranch(
                routes: [
                  GoRoute(
                    path: AppRoutes.explore,
                    name: 'explore',
                    builder: (context, state) => const DiscoverScreen(),
                  ),
                ],
              ),
              StatefulShellBranch(
                routes: [
                  GoRoute(
                    path: AppRoutes.calendar,
                    name: 'calendar',
                    builder: (context, state) => const CalendarScreen(),
                  ),
                ],
              ),
              StatefulShellBranch(
                routes: [
                  GoRoute(
                    path: AppRoutes.profile,
                    name: 'profile',
                    builder: (context, state) => const ProfileScreen(),
                  ),
                ],
              ),
            ],
          ),
          GoRoute(
            parentNavigatorKey: shellNavigatorKey,
            path: AppRoutes.library,
            name: 'library',
            pageBuilder: (context, state) {
              final rawStatus = state.uri.queryParameters['status'];
              final initialStatus = rawStatus == null
                  ? null
                  : ShowStatus.fromStorageKey(rawStatus);
              return NextEpMotion.slideFadePage(
                key: state.pageKey,
                child: LibraryScreen(initialStatus: initialStatus),
              );
            },
          ),
          GoRoute(
            parentNavigatorKey: shellNavigatorKey,
            path: AppRoutes.about,
            name: 'about',
            pageBuilder: (context, state) => NextEpMotion.slideFadePage(
              key: state.pageKey,
              child: const AboutScreen(),
            ),
          ),
          GoRoute(
            parentNavigatorKey: shellNavigatorKey,
            path: AppRoutes.catalogFeed,
            name: 'catalog_feed',
            pageBuilder: (context, state) {
              final feedKey = state.pathParameters['feedKey'] ?? '';
              final windowKey = state.uri.queryParameters['window'];
              return NextEpMotion.slideFadePage(
                key: state.pageKey,
                child: CatalogFeedScreen(
                  feed: CatalogFeedType.fromCacheKey(feedKey),
                  initialUpcomingWindow:
                      UpcomingWindow.fromStorageKey(windowKey),
                ),
              );
            },
          ),
          GoRoute(
            parentNavigatorKey: shellNavigatorKey,
            path: AppRoutes.personalizedFeed,
            name: 'personalized_feed',
            pageBuilder: (context, state) {
              final rawType = state.pathParameters['mediaType'] ?? 'movie';
              return NextEpMotion.slideFadePage(
                key: state.pageKey,
                child: PersonalizedFeedScreen(
                  mediaType: MediaType.fromStorageKey(rawType),
                ),
              );
            },
          ),
          GoRoute(
            parentNavigatorKey: shellNavigatorKey,
            path: AppRoutes.mediaDetail,
            name: 'media_detail',
            pageBuilder: (context, state) {
              final rawType = state.pathParameters['mediaType'] ?? 'movie';
              final externalId = state.pathParameters['externalId'] ?? '';
              return NextEpMotion.detailPage(
                key: state.pageKey,
                child: MediaDetailScreen(
                  mediaType: MediaType.fromStorageKey(rawType),
                  externalId: externalId,
                ),
              );
            },
          ),
        ],
      ),
    ],
  );

  ref.onDispose(router.dispose);
  return router;
});
