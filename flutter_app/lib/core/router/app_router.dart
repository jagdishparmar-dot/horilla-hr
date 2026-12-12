import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../features/attendance/attendance_screen.dart';
import '../../features/auth/app_lock.dart';
import '../../features/auth/login_screen.dart';
import '../../features/auth/server_url_screen.dart';
import '../../features/auth/splash_screen.dart';
import '../../features/home/home_screen.dart';
import '../../features/more/more_screen.dart';
import '../../features/notifications/notifications_screen.dart';
import '../../features/requests/requests_screen.dart';
import '../../features/shell/main_shell.dart';

/// Switch a shell tab by branch index (0 Home … 4 More).
void goShellTab(BuildContext context, int index) {
  StatefulNavigationShell.of(context).goBranch(
    index,
    initialLocation: index == StatefulNavigationShell.of(context).currentIndex,
  );
}

GoRouter buildAppRouter({
  required bool Function() isServerReady,
  required bool Function() isServerLoaded,
  required bool Function() isAuthenticated,
  required bool Function() isAuthUnknown,
  required Listenable refreshOn,
}) {
  return GoRouter(
    initialLocation: '/splash',
    refreshListenable: refreshOn,
    redirect: (context, state) {
      final loc = state.matchedLocation;

      if (!isServerLoaded()) {
        return loc == '/splash' ? null : '/splash';
      }
      if (!isServerReady()) {
        return loc == '/server-url' ? null : '/server-url';
      }
      if (isAuthUnknown()) {
        return loc == '/splash' ? null : '/splash';
      }
      if (!isAuthenticated()) {
        return loc == '/login' ? null : '/login';
      }
      // Signed in — leave splash/login/server setup.
      if (loc == '/splash' || loc == '/login' || loc == '/server-url') {
        return '/home';
      }
      return null;
    },
    routes: [
      GoRoute(path: '/splash', builder: (_, _) => const SplashScreen()),
      GoRoute(path: '/server-url', builder: (_, _) => const ServerUrlScreen()),
      GoRoute(path: '/login', builder: (_, _) => const LoginScreen()),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return AppLockGate(
            child: MainShell(navigationShell: navigationShell),
          );
        },
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/home',
                builder: (_, _) => const HomeScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/attendance',
                builder: (_, _) => const AttendanceScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/requests',
                builder: (_, _) => const RequestsScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/notifications',
                builder: (_, _) => const NotificationsScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/more',
                builder: (_, _) => const MoreScreen(),
              ),
            ],
          ),
        ],
      ),
    ],
  );
}
