import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/dio_client.dart';
import 'app_update_models.dart';

final appUpdateRepositoryProvider = Provider<AppUpdateRepository>((ref) {
  return AppUpdateRepository(ref.watch(dioProvider));
});

class AppUpdateRepository {
  AppUpdateRepository(this._dio);

  final Dio _dio;

  /// Fail-open: returns null when the server is unreachable or the payload
  /// is unexpected so a bad network never bricks the app.
  Future<AppUpdateConfig?> fetchConfig() async {
    try {
      final response = await _dio.get<dynamic>('/mobile/app-config/');
      final data = response.data;
      if (data is! Map) return null;
      return AppUpdateConfig.fromJson(Map<String, dynamic>.from(data));
    } catch (_) {
      return null;
    }
  }
}
