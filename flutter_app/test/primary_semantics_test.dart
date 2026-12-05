import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:horilla_employee/features/shell/app_bottom_nav_bar.dart';

void main() {
  testWidgets('bottom nav tabs expose selected Semantics labels', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          bottomNavigationBar: AppBottomNavBar(
            currentIndex: 0,
            unreadNotifications: 3,
            onTap: (_) {},
          ),
        ),
      ),
    );

    expect(find.bySemanticsLabel('Home'), findsOneWidget);
    expect(find.bySemanticsLabel('Attendance'), findsOneWidget);
    expect(find.bySemanticsLabel('Requests'), findsOneWidget);
    expect(find.bySemanticsLabel('More'), findsOneWidget);
    expect(find.bySemanticsLabel('Notifications, 3 unread'), findsOneWidget);
  });
}
