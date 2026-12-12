import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:horilla_employee/core/performance_budgets.dart';
import 'package:horilla_employee/features/home/home_provider.dart';
import 'package:horilla_employee/features/home/home_screen.dart';
import 'package:horilla_employee/features/home/models.dart';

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

  test('API timeout budgets are the documented SLOs', () {
    expect(
      PerformanceBudgets.apiConnectTimeout,
      const Duration(seconds: 20),
    );
    expect(
      PerformanceBudgets.apiReceiveTimeout,
      const Duration(seconds: 30),
    );
    expect(
      PerformanceBudgets.interactiveGetP95Target,
      const Duration(milliseconds: 1500),
    );
  });

  testWidgets(
    'home first content stays within the client latency budget',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      tester.view.padding = const FakeViewPadding(top: 48);
      tester.view.viewPadding = const FakeViewPadding(top: 48);
      addTearDown(tester.view.reset);

      final sw = Stopwatch()..start();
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
      sw.stop();

      expect(find.text('Ava'), findsOneWidget);
      expect(find.text('CHECK IN'), findsOneWidget);
      expect(
        sw.elapsed,
        lessThan(PerformanceBudgets.homeFirstContent),
        reason:
            'Home first content took ${sw.elapsedMilliseconds}ms; '
            'budget is ${PerformanceBudgets.homeFirstContent.inMilliseconds}ms',
      );
    },
  );
}
