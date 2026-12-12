/// Assembling "my team today" from four endpoints (same as horilla-hr-mobile).
library;

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/api/dio_client.dart';
import '../auth/auth_provider.dart';
import '../home/home_provider.dart';
import 'team_models.dart';

final teamRepositoryProvider = Provider<TeamRepository>((ref) {
  return TeamRepository(ref.watch(dioProvider));
});

final teamTodayProvider = FutureProvider<TeamToday>((ref) async {
  final session = ref.watch(authProvider).session;
  final homeId = ref.watch(mobileHomeProvider).asData?.value.employeeId;
  final selfId = session?.employeeId;
  final id = (selfId != null && selfId > 0) ? selfId : homeId;
  if (id == null || id <= 0) return TeamToday.empty;
  if (!(session?.isManager ?? false)) return TeamToday.empty;
  return ref.watch(teamRepositoryProvider).fetchToday(selfId: id);
});

class TeamRepository {
  TeamRepository(this._dio);

  final Dio _dio;

  static const _pageSize = 100;
  static const _maxPages = 10;

  Future<TeamToday> fetchToday({required int selfId, DateTime? now}) async {
    final today = now ?? DateTime.now();

    final reports = await directReports(selfId);
    if (reports.isEmpty) return TeamToday.empty;

    final day = DateFormat('yyyy-MM-dd').format(today);
    final results = await Future.wait([
      _names(reports.keys.toSet()),
      _rows('/attendance/attendance/', {'date_attendance': day}),
      _rows('/leave/request/', {'overall_leave': 'week'}),
    ]);
    final names = results[0] as Map<int, String>;
    final attendance = results[1] as List<Object?>;
    final leaveRows = results[2] as List<Object?>;

    final clockIns = <int, String>{};
    for (final row in attendance) {
      if (row is! Map) continue;
      final map = Map<String, dynamic>.from(row);
      final id = map['employee_id'];
      final clockIn = map['attendance_clock_in'];
      if (id is int && clockIn is String && clockIn.length >= 5) {
        clockIns[id] = clockIn.substring(0, 5);
        names.putIfAbsent(id, () => _flatName(map));
      }
    }

    final leaves = <TeamLeave>[];
    for (final row in leaveRows) {
      if (row is! Map) continue;
      final map = Map<String, dynamic>.from(row);
      if (map['status'] != 'approved') continue;
      final employee = map['employee_id'];
      final start = DateTime.tryParse('${map['start_date']}');
      final end = DateTime.tryParse('${map['end_date']}') ?? start;
      if (employee is! Map || employee['id'] is! int || start == null) {
        continue;
      }
      final id = employee['id'] as int;
      final name = '${employee['full_name'] ?? ''}'.trim();
      final type = map['leave_type_id'];
      leaves.add(
        TeamLeave(
          employeeId: id,
          name: name.isEmpty ? (names[id] ?? 'Employee') : name,
          start: start,
          end: end!,
          type: type is Map && type['name'] is String
              ? type['name'] as String
              : null,
        ),
      );
      if (name.isNotEmpty) names.putIfAbsent(id, () => name);
    }

    return TeamToday.build(
      reports: reports,
      names: names,
      clockIns: clockIns,
      leaves: leaves,
      today: today,
    );
  }

  Future<Map<int, String?>> directReports(int selfId) async {
    final reports = <int, String?>{};
    for (final row in await _rows('/employee/employee-work-information/')) {
      if (row is! Map) continue;
      final map = Map<String, dynamic>.from(row);
      final id = map['employee_id'];
      if (map['reporting_manager_id'] == selfId && id is int && id != selfId) {
        final position = map['job_position_name'];
        reports[id] = position is String && position.isNotEmpty
            ? position
            : null;
      }
    }
    return reports;
  }

  Future<Map<int, String>> _names(Set<int> ids) async {
    final names = <int, String>{};
    for (var page = 1; page <= _maxPages; page++) {
      final body = await _get('/employee/list/employees/', {
        'page_size': _pageSize,
        'page': page,
      });
      for (final row in _results(body)) {
        if (row is! Map) continue;
        final map = Map<String, dynamic>.from(row);
        final id = map['id'];
        if (id is int && ids.contains(id)) names[id] = _flatName(map);
      }
      if (names.length == ids.length || !_hasNext(body)) break;
    }
    return names;
  }

  Future<List<Object?>> _rows(
    String path, [
    Map<String, dynamic>? query,
  ]) async {
    final rows = <Object?>[];
    for (var page = 1; page <= _maxPages; page++) {
      final body = await _get(path, {
        ...?query,
        'page_size': _pageSize,
        'page': page,
      });
      rows.addAll(_results(body));
      if (!_hasNext(body)) break;
    }
    return rows;
  }

  Future<Object?> _get(String path, Map<String, dynamic> query) async {
    final response = await _dio.get<dynamic>(path, queryParameters: query);
    return response.data;
  }

  static List<Object?> _results(Object? body) => switch (body) {
    {'results': final List list} => list,
    final List list => list,
    _ => const [],
  };

  static bool _hasNext(Object? body) =>
      body is Map && body['next'] != null;

  static String _flatName(Map<String, dynamic> row) => [
    row['employee_first_name'],
    row['employee_last_name'],
  ].whereType<String>().where((s) => s.isNotEmpty).join(' ');
}
