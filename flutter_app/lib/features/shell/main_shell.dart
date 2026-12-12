import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../attendance/attendance_provider.dart';
import '../attendance/attendance_screen.dart';
import '../home/home_provider.dart';
import '../home/home_screen.dart';
import '../more/more_screen.dart';
import '../notifications/notifications_screen.dart';
import '../requests/requests_screen.dart';
import 'app_bottom_nav_bar.dart';

final shellIndexProvider = StateProvider<int>((ref) => 0);

/// Tabs that have been opened at least once this session (Home starts built).
final shellVisitedTabsProvider = StateProvider<Set<int>>((ref) => {0});

class MainShell extends ConsumerWidget {
  const MainShell({super.key});

  static const _pageCount = 5;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final index = ref.watch(shellIndexProvider);
    final visited = ref.watch(shellVisitedTabsProvider);
    final homeAsync = ref.watch(mobileHomeProvider);
    final unread = homeAsync.maybeWhen(
      data: (h) => h.unreadNotifications,
      orElse: () => 0,
    );

    // Lazy bodies: only build a tab the first time it is selected so cold
    // start does not fire Attendance / Requests / More / Notifications APIs.
    final pages = <Widget>[
      for (var i = 0; i < _pageCount; i++)
        visited.contains(i) ? _pageAt(i) : const SizedBox.shrink(),
    ];

    return Scaffold(
      body: IndexedStack(index: index, children: pages),
      bottomNavigationBar: AppBottomNavBar(
        currentIndex: index,
        unreadNotifications: unread,
        onTap: (i) {
          final previous = ref.read(shellIndexProvider);
          final nextVisited = {...ref.read(shellVisitedTabsProvider), i};
          ref.read(shellVisitedTabsProvider.notifier).state = nextVisited;
          ref.read(shellIndexProvider.notifier).state = i;
          if (i == 1 && previous != 1) {
            invalidateAttendance(ref);
            ref.invalidate(mobileHomeProvider);
          }
        },
      ),
    );
  }

  Widget _pageAt(int i) => switch (i) {
    0 => const HomeScreen(),
    1 => const AttendanceScreen(),
    2 => const RequestsScreen(),
    3 => const NotificationsScreen(),
    _ => const MoreScreen(),
  };
}
