import 'package:flutter_test/flutter_test.dart';
import 'package:horilla_employee/features/attendance/attendance_repository.dart';
import 'package:horilla_employee/features/attendance/models.dart';
import 'package:horilla_employee/features/requests/models.dart';
import 'package:horilla_employee/features/attendance/attendance_correction.dart';

void main() {
  group('attendanceCorrectionStatus', () {
    test('none when both flags false', () {
      expect(
        attendanceCorrectionStatus(
          isValidateRequest: false,
          isValidateRequestApproved: false,
        ),
        AttendanceCorrectionStatus.none,
      );
    });

    test('pending when validate request is open', () {
      expect(
        attendanceCorrectionStatus(
          isValidateRequest: true,
          isValidateRequestApproved: false,
        ),
        AttendanceCorrectionStatus.pending,
      );
    });

    test('pending wins when both flags true (safer)', () {
      expect(
        attendanceCorrectionStatus(
          isValidateRequest: true,
          isValidateRequestApproved: true,
        ),
        AttendanceCorrectionStatus.pending,
      );
    });

    test('approved when approved and not open', () {
      expect(
        attendanceCorrectionStatus(
          isValidateRequest: false,
          isValidateRequestApproved: true,
        ),
        AttendanceCorrectionStatus.approved,
      );
    });
  });

  group('AttendanceRecord.fromJson', () {
    test('parses correction flags and description', () {
      final record = AttendanceRecord.fromJson({
        'id': 11,
        'attendance_date': '2026-12-10',
        'is_validate_request': true,
        'is_validate_request_approved': false,
        'request_description': 'Forgot to punch',
        'attendance_clock_in': '09:00:00',
        'attendance_clock_out': '18:00:00',
      });

      expect(record.correctionStatus, AttendanceCorrectionStatus.pending);
      expect(record.isRequestPending, isTrue);
      expect(record.requestDescription, 'Forgot to punch');
    });

    test('approved when only approved flag is set', () {
      final record = AttendanceRecord.fromJson({
        'id': 12,
        'attendance_date': '2026-12-09',
        'is_validate_request': false,
        'is_validate_request_approved': true,
      });

      expect(record.correctionStatus, AttendanceCorrectionStatus.approved);
      expect(record.isRequestPending, isFalse);
    });
  });

  group('attendanceCorrectionItemFrom', () {
    test('builds a pending LeaveRequestItem for attendance', () {
      final day = AttendanceDay(
        date: DateTime(2026, 12, 10),
        status: AttendanceStatus.present,
        clockIn: '09:00',
        clockOut: '18:00',
        correctionStatus: AttendanceCorrectionStatus.pending,
        isRequestPending: true,
      );
      final item = attendanceCorrectionItemFrom(
        day: day,
        recordId: 11,
        reason: 'Battery dead',
      );

      expect(item.id, 11);
      expect(item.source, RequestSource.attendance);
      expect(item.status, RequestStatus.pending);
      expect(item.reason, 'Battery dead');
      expect(item.durationOverride, '09:00 to 18:00');
      expect(item.canCancel, isTrue);
    });

    test('builds an approved item that cannot cancel', () {
      final day = AttendanceDay(
        date: DateTime(2026, 12, 9),
        status: AttendanceStatus.present,
        clockIn: '09:15',
        clockOut: '17:45',
        correctionStatus: AttendanceCorrectionStatus.approved,
      );
      final item = attendanceCorrectionItemFrom(day: day, recordId: 12);

      expect(item.status, RequestStatus.approved);
      expect(item.canCancel, isFalse);
    });
  });
}
