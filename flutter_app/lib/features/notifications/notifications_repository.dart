import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/dio_client.dart';
import '../../core/api/paginated_fetch.dart';
import 'models.dart';

final notificationsRepositoryProvider = Provider<NotificationsRepository>((
  ref,
) {
  return NotificationsRepository(ref.watch(dioProvider));
});

class NotificationsRepository {
  NotificationsRepository(this._dio);

  final Dio _dio;

  Future<List<AppNotification>> fetchAll({int pageSize = 100}) async {
    try {
      return (await fetchAllPages(
            _dio,
            '/notifications/notifications/list/all',
            pageSize: pageSize,
          ))
          .map(AppNotification.fromJson)
          .where((n) => !n.deleted)
          .toList();
    } on DioException catch (e) {
      throwApi(e);
    }
  }

  Future<AppNotification> markAsRead(int id) async {
    try {
      final response = await _dio.post('/notifications/notifications/$id/');
      return AppNotification.fromJson(response.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throwApi(e);
    }
  }

  Future<void> markAllAsRead() async {
    try {
      await _dio.post('/notifications/notifications/bulk-read/');
    } on DioException catch (e) {
      throwApi(e);
    }
  }

  Future<void> delete(int id) async {
    try {
      await _dio.delete('/notifications/notifications/$id/');
    } on DioException catch (e) {
      throwApi(e);
    }
  }

  Future<void> deleteAll() async {
    try {
      await _dio.delete('/notifications/notifications/bulk-delete/');
    } on DioException catch (e) {
      throwApi(e);
    }
  }
}
