import 'package:dio/dio.dart';

/// Default page size for ClockMe list screens.
const kDefaultPageSize = 100;

/// Safety cap so a broken `next` link cannot loop forever.
const kDefaultMaxPages = 50;

/// Fetches every page of a DRF-style list (`{ results, next }`) or a bare list.
///
/// Extra [queryParameters] (filters, employee_id, date ranges) are kept on
/// every page. Stops when `next` is empty, the page has no rows, the response
/// is a bare list, or [maxPages] is reached.
Future<List<Map<String, dynamic>>> fetchAllPages(
  Dio dio,
  String path, {
  Map<String, dynamic>? queryParameters,
  int pageSize = kDefaultPageSize,
  int maxPages = kDefaultMaxPages,
}) async {
  final rows = <Map<String, dynamic>>[];
  var page = 1;

  while (page <= maxPages) {
    final response = await dio.get<dynamic>(
      path,
      queryParameters: {
        ...?queryParameters,
        'page': page,
        'page_size': pageSize,
      },
    );

    final data = response.data;
    if (data is List) {
      rows.addAll(_maps(data));
      break;
    }

    if (data is! Map) break;

    final pageRows = _maps(data['results']);
    rows.addAll(pageRows);

    final next = data['next']?.toString();
    final hasNext = next != null && next.isNotEmpty;
    if (!hasNext || pageRows.isEmpty) break;
    page += 1;
  }

  return rows;
}

List<Map<String, dynamic>> _maps(Object? raw) {
  if (raw is! List) return const [];
  return raw
      .whereType<Map>()
      .map((e) => Map<String, dynamic>.from(e))
      .toList();
}
