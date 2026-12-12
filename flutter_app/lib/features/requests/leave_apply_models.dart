/// Leave-apply helpers: breakdowns, holidays, forecast query/verdict.
library;

/// Half-day handling, as the server names it.
enum LeaveBreakdown {
  fullDay('full_day', 'Full day'),
  firstHalf('first_half', 'First half'),
  secondHalf('second_half', 'Second half');

  const LeaveBreakdown(this.wire, this.label);

  final String wire;
  final String label;
}

class Holiday {
  const Holiday({
    required this.id,
    required this.name,
    required this.startDate,
  });

  final int id;
  final String name;
  final DateTime startDate;

  static Holiday? fromJson(Object? value) {
    if (value is! Map) return null;
    final map = Map<String, dynamic>.from(value);
    final name = map['name'];
    final start = map['start_date'];
    final startDate = start is String ? DateTime.tryParse(start) : null;
    if (name is! String || name.isEmpty || startDate == null) return null;
    return Holiday(
      id: map['id'] is int ? map['id'] as int : 0,
      name: name,
      startDate: startDate,
    );
  }
}

/// Draft leave the apply form can estimate and submit.
class LeaveApplication {
  const LeaveApplication({
    required this.leaveTypeId,
    required this.startDate,
    required this.endDate,
    required this.startBreakdown,
    required this.endBreakdown,
    required this.reason,
  });

  final int leaveTypeId;
  final DateTime startDate;
  final DateTime endDate;
  final LeaveBreakdown startBreakdown;
  final LeaveBreakdown endBreakdown;
  final String reason;

  /// Calendar days, adjusted for half-days. Server owns weekends/holidays.
  double get estimatedDays {
    final span = endDate.difference(startDate).inDays + 1;
    if (span <= 0) return 0;
    if (span == 1) {
      return startBreakdown == LeaveBreakdown.fullDay ? 1 : 0.5;
    }
    var days = span.toDouble();
    if (startBreakdown != LeaveBreakdown.fullDay) days -= 0.5;
    if (endBreakdown != LeaveBreakdown.fullDay) days -= 0.5;
    return days;
  }

  LeaveForecastQuery get forecastQuery => LeaveForecastQuery(
        leaveTypeId: leaveTypeId,
        startDate: _date(startDate),
        endDate: _date(endDate),
        startBreakdown: startBreakdown,
        endBreakdown: endBreakdown,
      );

  static String _date(DateTime value) =>
      '${value.year.toString().padLeft(4, '0')}-'
      '${value.month.toString().padLeft(2, '0')}-'
      '${value.day.toString().padLeft(2, '0')}';
}

class LeaveForecastQuery {
  const LeaveForecastQuery({
    required this.leaveTypeId,
    required this.startDate,
    required this.endDate,
    required this.startBreakdown,
    required this.endBreakdown,
  });

  final int leaveTypeId;
  final String startDate;
  final String endDate;
  final LeaveBreakdown startBreakdown;
  final LeaveBreakdown endBreakdown;

  Map<String, String> toParams() => {
        'leave_type_id': '$leaveTypeId',
        'start_date': startDate,
        'end_date': endDate,
        'start_date_breakdown': startBreakdown.wire,
        'end_date_breakdown': endBreakdown.wire,
      };

  @override
  bool operator ==(Object other) =>
      other is LeaveForecastQuery &&
      other.leaveTypeId == leaveTypeId &&
      other.startDate == startDate &&
      other.endDate == endDate &&
      other.startBreakdown == startBreakdown &&
      other.endBreakdown == endBreakdown;

  @override
  int get hashCode => Object.hash(
        leaveTypeId,
        startDate,
        endDate,
        startBreakdown,
        endBreakdown,
      );
}

enum LeaveForecastKind {
  okNow('ok_now'),
  okForecast('ok_forecast'),
  short('short');

  const LeaveForecastKind(this.wire);

  final String wire;

  static LeaveForecastKind? fromWire(Object? value) {
    for (final kind in values) {
      if (kind.wire == value) return kind;
    }
    return null;
  }
}

class LeaveForecast {
  const LeaveForecast({
    required this.kind,
    required this.requestedDays,
    required this.balanceNow,
    required this.available,
    required this.pending,
    required this.shortBy,
    required this.limited,
    this.left,
    this.leftNow,
    this.resetOn,
    this.refilledOn,
  });

  final LeaveForecastKind kind;
  final double requestedDays;
  final double balanceNow;
  final double available;
  final double pending;
  final double shortBy;
  final bool limited;
  final double? left;
  final double? leftNow;
  final DateTime? resetOn;
  final DateTime? refilledOn;

  static LeaveForecast? fromJson(Object? value) {
    if (value is! Map) return null;
    final map = Map<String, dynamic>.from(value);
    final kind = LeaveForecastKind.fromWire(map['kind']);
    final days = _toDouble(map['requested_days']);
    if (kind == null || days == null) return null;
    final reset = map['reset_on'];
    final refilled = map['refilled_on'];
    return LeaveForecast(
      kind: kind,
      requestedDays: days,
      balanceNow: _toDouble(map['balance_now']) ?? 0,
      available: _toDouble(map['available']) ?? 0,
      pending: _toDouble(map['pending']) ?? 0,
      shortBy: _toDouble(map['short_by']) ?? 0,
      limited: map['limit_leave'] != false,
      left: _toDouble(map['left']),
      leftNow: _toDouble(map['left_now']),
      resetOn: reset is String ? DateTime.tryParse(reset) : null,
      refilledOn: refilled is String ? DateTime.tryParse(refilled) : null,
    );
  }
}

double? _toDouble(Object? value) => switch (value) {
      final double d => d,
      final int i => i.toDouble(),
      final String s => double.tryParse(s),
      _ => null,
    };

String formatLeaveDays(double days) {
  if (days == days.roundToDouble()) return days.toStringAsFixed(0);
  return days.toStringAsFixed(1);
}
