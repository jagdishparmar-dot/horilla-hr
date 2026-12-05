import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:horilla_employee/features/home/home_provider.dart';
import 'package:horilla_employee/features/home/home_screen.dart';
import 'package:horilla_employee/features/home/models.dart';

/// Common phone logical sizes × DPRs for ClockMe phone-first v1.
const _matrix = <({String name, Size logical, double dpr})>[
  (name: 'small phone 360×640 @2x', logical: Size(360, 640), dpr: 2),
  (name: 'iPhone-class 390×844 @3x', logical: Size(390, 844), dpr: 3),
  (name: 'Pixel-class 412×915 @2.625', logical: Size(412, 915), dpr: 2.625),
];

MobileHome _home() {
  return MobileHome(
    employeeId: 1,
    employeeName: 'Ava Stone',
    avatarUrl: null,
    isClockedIn: false,
    clockInTime: null,
    worked: '00:00:00',
    breakTime: '00:00:00',
    overtime: '00:00:00',
    geofenceEnabled: false,
    jobPosition: 'Designer',
    department: 'Product',
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final config in _matrix) {
    testWidgets('home fits ${config.name}', (tester) async {
      final physical = Size(
        config.logical.width * config.dpr,
        config.logical.height * config.dpr,
      );
      // ViewPadding is physical pixels; keep ~48 logical inset under the
      // status bar across DPRs.
      final padTop = 48 * config.dpr;
      tester.view.devicePixelRatio = config.dpr;
      tester.view.physicalSize = physical;
      tester.view.padding = FakeViewPadding(top: padTop);
      tester.view.viewPadding = FakeViewPadding(top: padTop);
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            mobileHomeProvider.overrideWith((ref) async => _home()),
          ],
          child: const MaterialApp(home: HomeScreen()),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 900));

      expect(tester.takeException(), isNull);
      expect(find.text('Ava'), findsOneWidget);
      expect(find.text('Check-in'), findsWidgets);
      expect(find.text('Work Schedule'), findsOneWidget);

      final nameTop = tester.getTopLeft(find.text('Ava')).dy;
      expect(nameTop, greaterThanOrEqualTo(48));

      // Content stays within the logical viewport.
      final schedule = tester.getRect(find.text('Work Schedule'));
      expect(schedule.left, greaterThanOrEqualTo(0));
      expect(schedule.right, lessThanOrEqualTo(config.logical.width + 0.5));
    });
  }
}
