import '../requests/models.dart';
import 'models.dart';

/// Correction lifecycle derived from Horilla attendance validate-request flags.
enum AttendanceCorrectionStatus { none, pending, approved }

/// Maps API flags to UI status. Open request wins over approved when both true.
AttendanceCorrectionStatus attendanceCorrectionStatus({
  required bool isValidateRequest,
  required bool isValidateRequestApproved,
}) {
  if (isValidateRequest) return AttendanceCorrectionStatus.pending;
  if (isValidateRequestApproved) return AttendanceCorrectionStatus.approved;
  return AttendanceCorrectionStatus.none;
}

extension AttendanceCorrectionStatusX on AttendanceCorrectionStatus {
  String get label => switch (this) {
    AttendanceCorrectionStatus.none => '',
    AttendanceCorrectionStatus.pending => 'Pending',
    AttendanceCorrectionStatus.approved => 'Approved',
  };

  String get semanticLabel => switch (this) {
    AttendanceCorrectionStatus.none => '',
    AttendanceCorrectionStatus.pending => 'Correction pending',
    AttendanceCorrectionStatus.approved => 'Correction approved',
  };

  RequestStatus? get asRequestStatus => switch (this) {
    AttendanceCorrectionStatus.none => null,
    AttendanceCorrectionStatus.pending => RequestStatus.pending,
    AttendanceCorrectionStatus.approved => RequestStatus.approved,
  };
}

/// Builds a [LeaveRequestItem] for the shared request details sheet.
LeaveRequestItem attendanceCorrectionItemFrom({
  required AttendanceDay day,
  required int recordId,
  String? reason,
  String? clockIn,
  String? clockOut,
}) {
  final inTime = clockIn ?? day.clockIn;
  final outTime = clockOut ?? day.clockOut;
  final window = inTime == null
      ? null
      : outTime == null
      ? inTime
      : '$inTime to $outTime';
  final status =
      day.correctionStatus.asRequestStatus ?? RequestStatus.pending;
  return LeaveRequestItem(
    id: recordId,
    title: 'Attendance correction',
    status: status,
    requestedDays: 1,
    startDate: day.date,
    endDate: day.date,
    kind: RequestKind.other,
    reason: reason,
    source: RequestSource.attendance,
    durationOverride: window,
  );
}
