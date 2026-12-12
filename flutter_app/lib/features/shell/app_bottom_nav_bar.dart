import 'package:flutter/material.dart';

import '../home/home_extra_sections.dart';

class AppBottomNavBar extends StatelessWidget {
  const AppBottomNavBar({
    super.key,
    required this.currentIndex,
    required this.onTap,
    this.unreadNotifications = 0,
  });

  final int currentIndex;
  final ValueChanged<int> onTap;
  final int unreadNotifications;

  static const _active = Color(0xFF2F6BFF);
  static const _inactive = Color(0xFF9CA3AF);
  static const _indicatorHeight = 3.0;
  static const _iconSize = 24.0;
  static const _barHeight = 64.0;

  static const _items = <_NavItem>[
    _NavItem(label: 'Home', icon: Icons.home_outlined, activeIcon: Icons.home_rounded),
    _NavItem(
      label: 'Attendance',
      icon: Icons.calendar_today_outlined,
      activeIcon: Icons.calendar_month_rounded,
    ),
    _NavItem(
      label: 'Requests',
      icon: Icons.description_outlined,
      activeIcon: Icons.description_rounded,
    ),
    _NavItem(
      label: 'Notifications',
      icon: Icons.notifications_none_rounded,
      activeIcon: Icons.notifications_rounded,
    ),
    _NavItem(label: 'More', icon: Icons.menu_rounded, activeIcon: Icons.menu_rounded),
  ];

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return Material(
      color: Colors.white,
      elevation: 2,
      shadowColor: Colors.black.withValues(alpha: 0.06),
      child: SizedBox(
        height: _barHeight + bottomInset,
        child: Padding(
          padding: EdgeInsets.only(bottom: bottomInset),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final tabWidth = constraints.maxWidth / _items.length;
              final indicatorWidth = tabWidth * 0.42;

              return Stack(
                clipBehavior: Clip.none,
                children: [
                  AnimatedPositioned(
                    duration: const Duration(milliseconds: 200),
                    curve: Curves.easeOutCubic,
                    left:
                        currentIndex * tabWidth +
                        (tabWidth - indicatorWidth) / 2,
                    top: 0,
                    width: indicatorWidth,
                    child: Container(
                      height: _indicatorHeight,
                      decoration: BoxDecoration(
                        color: _active,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  Row(
                    children: [
                      for (var i = 0; i < _items.length; i++)
                        Expanded(
                          child: _NavTab(
                            item: _items[i],
                            selected: currentIndex == i,
                            badgeCount: i == 3 ? unreadNotifications : 0,
                            onTap: () => onTap(i),
                          ),
                        ),
                    ],
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _NavItem {
  const _NavItem({
    required this.label,
    required this.icon,
    required this.activeIcon,
  });

  final String label;
  final IconData icon;
  final IconData activeIcon;
}

class _NavTab extends StatelessWidget {
  const _NavTab({
    required this.item,
    required this.selected,
    required this.onTap,
    this.badgeCount = 0,
  });

  final _NavItem item;
  final bool selected;
  final VoidCallback onTap;
  final int badgeCount;

  @override
  Widget build(BuildContext context) {
    final color =
        selected ? AppBottomNavBar._active : AppBottomNavBar._inactive;

    Widget icon = Icon(
      selected ? item.activeIcon : item.icon,
      color: color,
      size: AppBottomNavBar._iconSize,
    );

    if (badgeCount > 0) {
      icon = Badge(
        label: Text('$badgeCount'),
        backgroundColor: homeRed,
        child: icon,
      );
    }

    final semanticLabel = badgeCount > 0
        ? '${item.label}, $badgeCount unread'
        : item.label;

    return Semantics(
      button: true,
      selected: selected,
      label: semanticLabel,
      child: InkWell(
        onTap: onTap,
        splashFactory: NoSplash.splashFactory,
        splashColor: Colors.transparent,
        highlightColor: Colors.transparent,
        child: SizedBox(
          height: AppBottomNavBar._barHeight,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const SizedBox(height: 6),
              ExcludeSemantics(child: icon),
              const SizedBox(height: 4),
              ExcludeSemantics(
                child: Text(
                  item.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    height: 1.1,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: color,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
