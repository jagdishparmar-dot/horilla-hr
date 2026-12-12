import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../attendance/attendance_provider.dart';
import '../home/home_provider.dart';
import 'app_bottom_nav_bar.dart';

/// Mirrors the active shell branch for logout reset and older callers.
final shellIndexProvider = StateProvider<int>((ref) => 0);

/// Kept so existing logout code can clear it; branch stacks replace visit tracking.
final shellVisitedTabsProvider = StateProvider<Set<int>>((ref) => {0});

/// Chrome around go_router's five tab branches (per-tab Navigator stacks).
class MainShell extends ConsumerWidget {
  const MainShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final index = navigationShell.currentIndex;
    final unread = ref.watch(unreadNotificationsProvider);

    if (ref.read(shellIndexProvider) != index) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (ref.read(shellIndexProvider) != index) {
          ref.read(shellIndexProvider.notifier).state = index;
        }
      });
    }

    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: AppBottomNavBar(
        currentIndex: index,
        unreadNotifications: unread,
        onTap: (i) {
          final previous = navigationShell.currentIndex;
          navigationShell.goBranch(
            i,
            // Re-tapping the active tab pops to its root.
            initialLocation: i == previous,
          );
          if (i == 1 && previous != 1) {
            invalidateAttendance(ref);
          }
        },
      ),
    );
  }
}
