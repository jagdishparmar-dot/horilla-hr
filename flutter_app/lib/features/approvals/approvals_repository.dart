/// Fetching and deciding a manager's approvals (paths match horilla-hr-mobile).
library;

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_exception.dart';
import '../../core/api/dio_client.dart';
import 'approval_models.dart';

final approvalsRepositoryProvider = Provider<ApprovalsRepository>((ref) {
  return ApprovalsRepository(ref.watch(dioProvider));
});

typedef _Parse = ApprovalItem? Function(Object?);

class ApprovalsRepository {
  ApprovalsRepository(this._dio);

  final Dio _dio;

  static const _pageSize = 100;
  static const _maxPages = 5;

  Future<ApprovalInbox> fetchInbox({
    required int selfId,
    String? currencySymbol,
  }) async {
    final sources = <(String, Map<String, dynamic>, _Parse)>[
      (
        '/leave/request/',
        {'status': 'requested'},
        (v) => ApprovalItem.fromLeave(v, selfId: selfId),
      ),
      (
        '/leave/request/',
        {'status': 'cancel_requested'},
        (v) => ApprovalItem.fromLeaveCancellation(v, selfId: selfId),
      ),
      (
        '/leave/allocation-request/',
        const {},
        (v) => ApprovalItem.fromAllocation(v, selfId: selfId),
      ),
      (
        '/attendance/attendance-request/',
        const {},
        (v) => ApprovalItem.fromAttendanceRequest(v, selfId: selfId),
      ),
      (
        '/base/shift-requests/',
        const {},
        (v) => ApprovalItem.fromShift(v, selfId: selfId),
      ),
      (
        '/base/worktype-requests/',
        const {},
        (v) => ApprovalItem.fromWorkType(v, selfId: selfId),
      ),
      (
        '/payroll/reimbusement/',
        const {},
        (v) => ApprovalItem.fromReimbursement(
          v,
          selfId: selfId,
          currencySymbol: currencySymbol,
        ),
      ),
    ];

    final failures = <Object>[];
    final results = await Future.wait(
      sources.map((s) async {
        try {
          return await _allPages(s.$1, s.$2, s.$3);
        } catch (e) {
          failures.add(e);
          return const <ApprovalItem>[];
        }
      }),
    );
    if (failures.length == sources.length) {
      throw failures.first;
    }

    final items = results.expand((r) => r).toList()
      ..sort((a, b) {
        if (a.submitted == null && b.submitted == null) return 0;
        if (a.submitted == null) return 1;
        if (b.submitted == null) return -1;
        return b.submitted!.compareTo(a.submitted!);
      });
    return ApprovalInbox(items);
  }

  Future<List<ApprovalItem>> _allPages(
    String path,
    Map<String, dynamic> query,
    _Parse parse,
  ) async {
    final rows = <Object?>[];
    for (var page = 1; page <= _maxPages; page++) {
      final body = await _get(path, {
        ...query,
        'page_size': _pageSize,
        'page': page,
      });
      rows.addAll(_results(body));
      if (!_hasNext(body)) break;
    }
    return rows.map(parse).whereType<ApprovalItem>().toList();
  }

  Future<void> decide(ApprovalItem item, {required bool approve}) async {
    if (!approve && !item.canReject) {
      throw ApiException("This request can't be rejected from the app.");
    }
    final id = item.id;
    try {
      switch (item.kind) {
        case ApprovalKind.leave:
          await _send('PUT', '/leave/${approve ? 'approve' : 'reject'}/$id/');
        case ApprovalKind.leaveCancellation:
          await _send(
            'PUT',
            '/leave/cancellation-${approve ? 'approve' : 'reject'}/$id/',
          );
        case ApprovalKind.allocation:
          await _send(
            'PUT',
            '/leave/allocation-${approve ? 'approve' : 'reject'}/$id/',
          );
        case ApprovalKind.attendance:
          await _send('PUT', '/attendance/attendance-request-approve/$id');
        case ApprovalKind.shift:
          await (approve
              ? _send('PUT', '/base/shift-request-approve/$id')
              : _send('POST', '/base/shift-request-cancel/$id'));
        case ApprovalKind.workType:
          await _decideWorkType(id, approve: approve);
        case ApprovalKind.reimbursement:
          await _send(
            'POST',
            '/payroll/reimbusement-approve-reject/$id',
            data: {
              'status': approve ? 'approved' : 'rejected',
              if (item.encashAmount != null) 'amount': item.encashAmount,
            },
          );
      }
    } on DioException catch (e) {
      if (e.response?.statusCode == 401) {
        throw ApiException(
          "You don't have permission to decide this request.",
        );
      }
      throwApi(e);
    }
  }

  Future<void> _decideWorkType(int id, {required bool approve}) async {
    if (!approve) {
      await _send('PUT', '/base/worktype-requests-cancel/$id/');
      return;
    }
    try {
      await _send('PUT', '/base/worktype-requests-approve/$id/');
    } on ApiException {
      final current = await _get('/base/worktype-requests/$id/', const {});
      if (current is Map && current['approved'] == true) return;
      rethrow;
    }
  }

  Future<void> _send(String method, String path, {Object? data}) async {
    final Response<dynamic> response;
    try {
      response = await _dio.request<dynamic>(
        path,
        data: data,
        options: Options(method: method),
      );
    } on DioException catch (e) {
      if (e.response?.statusCode == 401) {
        throw ApiException(
          "You don't have permission to decide this request.",
        );
      }
      throwApi(e);
    }
    final body = response.data;
    if (body is Map) {
      final error = body['error'];
      if (error is String && error.trim().isNotEmpty) {
        throw ApiException(error.trim());
      }
      if (body['status'] == 'failed') {
        throw ApiException('The server did not accept that decision.');
      }
    }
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

  static bool _hasNext(Object? body) => body is Map && body['next'] != null;
}
