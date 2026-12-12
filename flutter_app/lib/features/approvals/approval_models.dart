/// Manager queue normalised from six Horilla sources (same as horilla-hr-mobile).
library;

import 'package:intl/intl.dart';

enum ApprovalFilter {
  all('All'),
  leave('Leave'),
  workType('Work type'),
  expense('Expense'),
  attendance('Attendance');

  const ApprovalFilter(this.label);

  final String label;
}

enum ApprovalKind {
  leave('Leave', ApprovalFilter.leave),
  leaveCancellation('Leave cancellation', ApprovalFilter.leave),
  allocation('Leave allocation', ApprovalFilter.leave),
  attendance('Attendance fix', ApprovalFilter.attendance),
  shift('Shift change', ApprovalFilter.workType),
  workType('Work type', ApprovalFilter.workType),
  reimbursement('Reimbursement', ApprovalFilter.expense);

  const ApprovalKind(this.label, this.filter);

  final String label;
  final ApprovalFilter filter;
}

class ApprovalItem {
  const ApprovalItem({
    required this.kind,
    required this.id,
    required this.employeeId,
    required this.name,
    required this.ask,
    this.reason,
    this.submitted,
    this.warning,
    this.canReject = true,
    this.encashAmount,
  });

  final ApprovalKind kind;
  final int id;
  final int employeeId;
  final String name;
  final String ask;
  final String? reason;
  final DateTime? submitted;
  final String? warning;
  final bool canReject;
  final double? encashAmount;

  String get key => '${kind.name}-$id';

  static final _day = DateFormat('d MMM');

  static String? _joined(List<String> lines) =>
      lines.isEmpty ? null : lines.join(' ');

  static ApprovalItem? fromLeave(
    Object? v, {
    required int selfId,
    bool canReject = true,
  }) {
    if (v is! Map || v['status'] != 'requested') return null;
    final map = Map<String, dynamic>.from(v);
    final employee = _nested(map['employee_id']);
    if (employee == null || employee.$1 == selfId) return null;
    final start = _date(map['start_date']);
    final end = _date(map['end_date']);
    final days = _num(map['requested_days']);
    final clashes = map['leave_clashes_count'];
    return ApprovalItem(
      kind: ApprovalKind.leave,
      id: _int(map['id']),
      employeeId: employee.$1,
      name: employee.$2,
      ask: [
        _nestedName(map['leave_type_id']) ?? 'Leave',
        if (start != null) _range(start, end),
        if (days != null) _days(days),
      ].join(' · '),
      warning: _joined([
        if (clashes is int && clashes > 0)
          'Overlaps $clashes approved '
              '${clashes == 1 ? 'leave' : 'leaves'} in the team.',
        if (!canReject) 'To reject this request, use Horilla on the web.',
      ]),
      canReject: canReject,
    );
  }

  static ApprovalItem? fromLeaveCancellation(
    Object? v, {
    required int selfId,
  }) {
    if (v is! Map || v['status'] != 'cancel_requested') return null;
    final map = Map<String, dynamic>.from(v);
    final employee = _nested(map['employee_id']);
    if (employee == null || employee.$1 == selfId) return null;
    final start = _date(map['start_date']);
    final end = _date(map['end_date']);
    final days = _num(map['requested_days']);
    return ApprovalItem(
      kind: ApprovalKind.leaveCancellation,
      id: _int(map['id']),
      employeeId: employee.$1,
      name: employee.$2,
      ask: [
        'Cancel ${_nestedName(map['leave_type_id']) ?? 'leave'}',
        if (start != null) _range(start, end),
        if (days != null) _days(days),
      ].join(' · '),
      warning: 'The leave stays approved until this is decided.',
    );
  }

  static ApprovalItem? fromAllocation(Object? v, {required int selfId}) {
    if (v is! Map || v['status'] != 'requested') return null;
    final map = Map<String, dynamic>.from(v);
    final employee = _nested(map['employee_id']);
    if (employee == null || employee.$1 == selfId) return null;
    final days = _num(map['requested_days']);
    return ApprovalItem(
      kind: ApprovalKind.allocation,
      id: _int(map['id']),
      employeeId: employee.$1,
      name: employee.$2,
      ask: [
        _nestedName(map['leave_type_id']) ?? 'Leave',
        if (days != null) '+${_days(days)}',
      ].join(' · '),
      reason: _text(map['description']),
    );
  }

  static ApprovalItem? fromAttendanceRequest(Object? v, {required int selfId}) {
    if (v is! Map) return null;
    final map = Map<String, dynamic>.from(v);
    final employeeId = map['employee_id'];
    if (employeeId is! int || employeeId == selfId) return null;
    final date = _date(map['attendance_date']);
    final inTime = _hm(map['attendance_clock_in']);
    final outTime = _hm(map['attendance_clock_out']);
    return ApprovalItem(
      kind: ApprovalKind.attendance,
      id: _int(map['id']),
      employeeId: employeeId,
      name: _flatName(map),
      ask: [
        date == null ? 'Correction' : 'Correction for ${_day.format(date)}',
        if (inTime != null) '$inTime–${outTime ?? '…'}',
      ].join(' · '),
      reason: _text(map['request_description']),
      canReject: false,
    );
  }

  static ApprovalItem? fromShift(Object? v, {required int selfId}) =>
      _fromShiftLike(v, selfId: selfId, kind: ApprovalKind.shift);

  static ApprovalItem? fromWorkType(Object? v, {required int selfId}) =>
      _fromShiftLike(v, selfId: selfId, kind: ApprovalKind.workType);

  static ApprovalItem? _fromShiftLike(
    Object? v, {
    required int selfId,
    required ApprovalKind kind,
  }) {
    if (v is! Map) return null;
    final map = Map<String, dynamic>.from(v);
    if (map['approved'] == true || map['canceled'] == true) return null;
    final employeeId = map['employee_id'];
    if (employeeId is! int || employeeId == selfId) return null;

    final isShift = kind == ApprovalKind.shift;
    final to = _text(map[isShift ? 'shift_name' : 'work_type_name']);
    final from = _text(
      map[isShift ? 'previous_shift_name' : 'previous_work_type_name'],
    );
    final start = _date(map['requested_date']);
    final till = _date(map['requested_till']);
    final permanent =
        map[isShift ? 'is_permanent_shift' : 'is_permanent_work_type'] == true;

    return ApprovalItem(
      kind: kind,
      id: _int(map['id']),
      employeeId: employeeId,
      name: _flatName(map),
      ask: [
        from == null ? (to ?? kind.label) : '$from → ${to ?? '?'}',
        if (start != null)
          permanent
              ? 'from ${_day.format(start)}, permanent'
              : _range(start, till),
      ].join(' · '),
      reason: _text(map['description']),
      submitted: _date(map['created_at']),
    );
  }

  static ApprovalItem? fromReimbursement(
    Object? v, {
    required int selfId,
    String? currencySymbol,
  }) {
    if (v is! Map || v['status'] != 'requested') return null;
    final map = Map<String, dynamic>.from(v);
    final employeeId = map['employee_id'];
    if (employeeId is! int || employeeId == selfId) return null;
    final amount = _num(map['amount']);
    final isEncashment = map['type'] != null && map['type'] != 'reimbursement';
    return ApprovalItem(
      kind: ApprovalKind.reimbursement,
      id: _int(map['id']),
      employeeId: employeeId,
      name: _text(map['employee_full_name']) ?? 'Employee',
      ask: [
        _text(map['title']) ?? 'Reimbursement',
        if (amount != null) '${currencySymbol ?? ''}${_money(amount)}',
      ].join(' · '),
      reason: _text(map['description']),
      submitted: _date(map['created_at']),
      encashAmount: isEncashment ? amount : null,
    );
  }

  static (int, String)? _nested(Object? v) {
    if (v is! Map) return null;
    final map = Map<String, dynamic>.from(v);
    final id = map['id'];
    if (id is! int) return null;
    return (id, _text(map['full_name']) ?? 'Employee');
  }

  static String? _nestedName(Object? v) =>
      v is Map ? _text(Map<String, dynamic>.from(v)['name']) : null;

  static String _flatName(Map<String, dynamic> v) {
    final name = [
      _text(v['employee_first_name']),
      _text(v['employee_last_name']),
    ].whereType<String>().join(' ');
    return name.isEmpty ? 'Employee' : name;
  }

  static String? _text(Object? v) =>
      v is String && v.trim().isNotEmpty ? v.trim() : null;

  static int _int(Object? v) => v is int ? v : 0;

  static double? _num(Object? v) => switch (v) {
    final int i => i.toDouble(),
    final double d => d,
    final String s => double.tryParse(s),
    _ => null,
  };

  static DateTime? _date(Object? v) =>
      v is String ? DateTime.tryParse(v)?.toLocal() : null;

  static String? _hm(Object? v) =>
      v is String && v.length >= 5 ? v.substring(0, 5) : null;

  static String _range(DateTime start, DateTime? end) =>
      end == null || _sameDay(start, end)
      ? _day.format(start)
      : '${_day.format(start)} – ${_day.format(end)}';

  static bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  static String _days(double d) {
    final text = d == d.roundToDouble()
        ? d.toStringAsFixed(0)
        : d.toStringAsFixed(1);
    return '$text ${d == 1 ? 'day' : 'days'}';
  }

  static String _money(double d) =>
      d == d.roundToDouble() ? d.toStringAsFixed(0) : d.toStringAsFixed(2);
}

class ApprovalInbox {
  const ApprovalInbox(this.items);

  final List<ApprovalItem> items;

  static const empty = ApprovalInbox([]);

  int countFor(ApprovalFilter filter) => filter == ApprovalFilter.all
      ? items.length
      : items.where((i) => i.kind.filter == filter).length;

  List<ApprovalItem> visible(ApprovalFilter filter) =>
      filter == ApprovalFilter.all
      ? items
      : items.where((i) => i.kind.filter == filter).toList();
}
