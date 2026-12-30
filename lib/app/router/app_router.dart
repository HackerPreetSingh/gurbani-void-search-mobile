import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/database/local_database.dart';
import '../../core/di/core_providers.dart';
import '../../features/about/presentation/about_page.dart';
import '../../features/foundation/presentation/foundation_page.dart';
import '../../features/search/presentation/search_screen.dart';
import '../../features/settings/presentation/settings_page.dart';
import '../../features/search/shabad/presentation/shabad_screen.dart';
import '../../features/search/shabad/presentation/sggs_ang_screen.dart';
import '../../features/hukamnama/presentation/hukamnama_screen.dart';
import '../../features/calendar/presentation/calendar_screen.dart';
import '../shell/app_shell.dart';

import '../../features/search/presentation/nitnem_screen.dart';
import '../../features/search/bani/presentation/bani_screen.dart';
import '../../features/tracker/presentation/tracker_list_screen.dart';
import '../../features/tracker/presentation/tracker_creation_wizard.dart';
import '../../features/tracker/presentation/tracker_details_page.dart';

abstract final class AppRoute {
  static const search = '/';
  static const nitnem = '/nitnem';
  static const hukamnama = '/hukamnama';
  static const calendar = '/calendar';
  static const tracker = '/tracker';
  static const about = '/about';
  static const settings = '/about/settings';
  static const shabad = '/shabad';
  static const foundation = '/foundation';
}

/// Navigator of the tabs (inside [AppShell]). Screens opened with Navigator.push
/// (Prakarans) live here; tapping the open tab again pops back to its first screen.
final shellNavigatorKey = GlobalKey<NavigatorState>();

GoRouter createAppRouter(Ref ref) {
  final dbListenable = ValueNotifier<AsyncValue<DatabaseStatus>>(const AsyncLoading());
  
  ref.listen(databaseStatusProvider, (_, next) {
    dbListenable.value = next;
  }, fireImmediately: true);

  return GoRouter(
    initialLocation: AppRoute.search,
    refreshListenable: dbListenable,
    redirect: (context, state) {
      // Logic for redirection removed to allow all tabs to be accessible.
      // Database missing screens will be handled inside specific tabs.
      return null;
    },
    routes: [
      GoRoute(
        path: AppRoute.foundation,
        builder: (context, state) => const FoundationPage(),
      ),
      ShellRoute(
        navigatorKey: shellNavigatorKey,
        builder: (BuildContext context, GoRouterState state, Widget child) {
          return AppShell(currentPath: state.uri.path, child: child);
        },
        routes: [
          GoRoute(
            path: AppRoute.search,
            builder: (BuildContext context, GoRouterState state) {
              return const SearchScreen();
            },
          ),
          GoRoute(
            path: AppRoute.nitnem,
            builder: (BuildContext context, GoRouterState state) {
              return const NitnemScreen();
            },
          ),
          GoRoute(
            path: AppRoute.hukamnama,
            builder: (BuildContext context, GoRouterState state) {
              return const HukamnamaScreen();
            },
          ),
          GoRoute(
            path: AppRoute.calendar,
            builder: (BuildContext context, GoRouterState state) {
              return const CalendarScreen();
            },
          ),
          GoRoute(
            path: AppRoute.tracker,
            builder: (BuildContext context, GoRouterState state) {
              return const TrackerListScreen();
            },
          ),
          GoRoute(
            path: '/tracker/create',
            builder: (BuildContext context, GoRouterState state) {
              return const TrackerCreationWizard();
            },
          ),
          GoRoute(
            path: '/tracker/:id',
            builder: (BuildContext context, GoRouterState state) {
              final id = state.pathParameters['id']!;
              return TrackerDetailsPage(trackerId: id);
            },
          ),
          GoRoute(
            path: AppRoute.about,
            builder: (BuildContext context, GoRouterState state) {
              return const AboutPage();
            },
          ),
          GoRoute(
            path: AppRoute.settings,
            builder: (BuildContext context, GoRouterState state) {
              return const SettingsPage();
            },
          ),
          GoRoute(
            path: '/shabad/:id',
            builder: (BuildContext context, GoRouterState state) {
              final id = state.pathParameters['id']!;
              final highlightId = state.uri.queryParameters['verseId'];
              return ShabadScreen(shabadId: id, highlightVerseId: highlightId);
            },
          ),
          GoRoute(
            path: '/sggs/:ang',
            builder: (BuildContext context, GoRouterState state) {
              final ang = int.tryParse(state.pathParameters['ang'] ?? '1') ?? 1;
              return SggsAngScreen(initialAng: ang);
            },
          ),
          GoRoute(
            path: '/nitnem/:id',
            builder: (BuildContext context, GoRouterState state) {
              final id = int.parse(state.pathParameters['id']!);
              final highlightId = state.uri.queryParameters['verseId'];
              return BaniScreen(baniId: id, highlightVerseId: highlightId);
            },
          ),
        ],
      ),
    ],
  );
}
