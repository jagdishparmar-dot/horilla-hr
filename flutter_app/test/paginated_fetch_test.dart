import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:horilla_employee/core/api/paginated_fetch.dart';

void main() {
  Dio clientFor(_ScriptAdapter adapter) {
    final dio = Dio(
      BaseOptions(
        baseUrl: 'https://example.test/api/v1',
        headers: const {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
      ),
    );
    dio.httpClientAdapter = adapter;
    return dio;
  }

  test('walks DRF next pages until exhausted', () async {
    final calls = <Map<String, dynamic>>[];
    final dio = clientFor(
      _ScriptAdapter((options) async {
        calls.add(Map<String, dynamic>.from(options.queryParameters));
        final page = int.parse('${options.queryParameters['page'] ?? 1}');
        if (page == 1) {
          return _json({
            'count': 3,
            'next': 'https://example.test/api/v1/items/?page=2',
            'previous': null,
            'results': [
              {'id': 1},
              {'id': 2},
            ],
          });
        }
        if (page == 2) {
          return _json({
            'count': 3,
            'next': null,
            'previous': 'https://example.test/api/v1/items/?page=1',
            'results': [
              {'id': 3},
            ],
          });
        }
        fail('unexpected page $page');
      }),
    );

    final rows = await fetchAllPages(dio, '/items/', pageSize: 2);

    expect(rows.map((r) => r['id']), [1, 2, 3]);
    expect(calls, [
      {'page': 1, 'page_size': 2},
      {'page': 2, 'page_size': 2},
    ]);
  });

  test('returns a bare list in one shot', () async {
    final dio = clientFor(
      _ScriptAdapter((options) async {
        return _json([
          {'id': 9},
          {'id': 8},
        ]);
      }),
    );

    final rows = await fetchAllPages(dio, '/items/');
    expect(rows.map((r) => r['id']), [9, 8]);
  });

  test('keeps extra query params while paging', () async {
    final calls = <Map<String, dynamic>>[];
    final dio = clientFor(
      _ScriptAdapter((options) async {
        calls.add(Map<String, dynamic>.from(options.queryParameters));
        final page = int.parse('${options.queryParameters['page'] ?? 1}');
        if (page == 1) {
          return _json({
            'next': 'https://example.test/api/v1/items/?page=2',
            'results': [
              {'id': 1},
            ],
          });
        }
        return _json({
          'next': null,
          'results': [
            {'id': 2},
          ],
        });
      }),
    );

    final rows = await fetchAllPages(
      dio,
      '/payroll/contract/',
      queryParameters: {'employee_id': 7},
      pageSize: 1,
    );

    expect(rows.map((r) => r['id']), [1, 2]);
    expect(calls.first['employee_id'], 7);
    expect(calls.last['employee_id'], 7);
  });

  test('stops at maxPages even if next keeps coming', () async {
    final dio = clientFor(
      _ScriptAdapter((options) async {
        final page = int.parse('${options.queryParameters['page'] ?? 1}');
        return _json({
          'next': 'https://example.test/api/v1/items/?page=${page + 1}',
          'results': [
            {'id': page},
          ],
        });
      }),
    );

    final rows = await fetchAllPages(dio, '/items/', pageSize: 1, maxPages: 3);
    expect(rows.map((r) => r['id']), [1, 2, 3]);
  });
}

ResponseBody _json(Object data) {
  return ResponseBody.fromString(
    jsonEncode(data),
    200,
    headers: {
      Headers.contentTypeHeader: ['application/json'],
    },
  );
}

class _ScriptAdapter implements HttpClientAdapter {
  _ScriptAdapter(this._handler);

  final Future<ResponseBody> Function(RequestOptions options) _handler;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) {
    return _handler(options);
  }
}
