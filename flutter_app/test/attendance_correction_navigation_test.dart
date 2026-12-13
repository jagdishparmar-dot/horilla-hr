import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:horilla_employee/features/attendance/attendance_provider.dart';
import 'package:horilla_employee/features/attendance/attendance_screen.dart';
import 'package:horilla_employee/features/attendance/models.dart';
import 'package:horilla_employee/features/home/home_provider.dart';
import 'package:horilla_employee/features/home/models.dart';
import 'package:horilla_employee/features/requests/attendance_correction_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> pumpAttendance(
    WidgetTester tester, {
    required List<AttendanceDay> days,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          mobileHomeProvider.overrideWith((ref) async => _home()),
          attendanceWeekDaysProvider.overrideWith((ref) => AsyncData(days)),
          attendanceShiftDaysProvider.overrideWith(
            (ref) => const AsyncData(<AttendanceDay>[]),
          ),
        ],
        child: const MaterialApp(home: AttendanceScreen()),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  testWidgets('shows pending correction chip on activity row', (tester) async {
    await pumpAttendance(
      tester,
      days: [
        AttendanceDay(
          date: DateTime(2026, 12, 10),
          status: AttendanceStatus.present,
          clockIn: '09:00',
          clockOut: '18:00',
          workedLabel: '09:00 hrs',
          correctionStatus: AttendanceCorrectionStatus.pending,
          isRequestPending: true,
          recordId: 11,
          requestDescription: 'Forgot punch',
          hasSchedule: true,
        ),
      ],
    );

    expect(find.byKey(const Key('correction-status-pending')), findsOneWidget);
    expect(find.text('Pending'), findsWidgets);
  });

  testWidgets('none status opens correction form', (tester) async {
    await pumpAttendance(
      tester,
      days: [
        AttendanceDay(
          date: DateTime(2026, 12, 10),
          status: AttendanceStatus.present,
          clockIn: '09:00',
          clockOut: '18:00',
          workedLabel: '09:00 hrs',
          hasSchedule: true,
        ),
      ],
    );

    await tester.tap(find.text('09:00 — 18:00'));
    await tester.pumpAndSettle();

    expect(find.byType(AttendanceCorrectionScreen), findsOneWidget);
    expect(find.text('Attendance Correction'), findsOneWidget);
  });
}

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
  );
}
