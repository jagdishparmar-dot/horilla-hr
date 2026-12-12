/// Enrolment upload for the company face-detection reference photo.
library;

import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/dio_client.dart';
import '../../core/config.dart';

final facedetectionRepositoryProvider = Provider<FacedetectionRepository>((
  ref,
) {
  return FacedetectionRepository(ref.watch(dioProvider));
});

/// Company face-detection toggle from `GET /api/facedetection/config/`.
///
/// Does not mutate [authProvider] here — callers sync the session via listen
/// / post-frame update (mutating auth inside a provider build is illegal).
final faceDetectionConfigProvider = FutureProvider<bool>((ref) async {
  return ref.watch(facedetectionRepositoryProvider).fetchCompanyEnabled();
});

class FacedetectionRepository {
  FacedetectionRepository(this._dio);

  final Dio _dio;

  String get _host => AppConfig.mediaOrigin;

  /// Company toggle (`FaceDetection.start`) from `GET /api/facedetection/config/`.
  /// Returns false if the app is missing or the call fails.
  Future<bool> fetchCompanyEnabled() async {
    try {
      final response = await _dio.get<dynamic>('$_host/api/facedetection/config/');
      final data = response.data;
      if (data is Map) {
        return data['start'] == true;
      }
      return false;
    } on DioException catch (e) {
      final code = e.response?.statusCode;
      if (code == 404 || code == 403) return false;
      // Network / other — leave session as-is by rethrowing only if needed;
      // More prefers hide over a hard error.
      return false;
    }
  }

  /// Upserts the employee's one reference image.
  ///
  /// Mounted at `/api/facedetection/` (not under `/api/v1`), so the URL is
  /// absolute against [AppConfig.mediaOrigin].
  Future<void> uploadReference(Uint8List jpegBytes) async {
    try {
      await _dio.post<dynamic>(
        '$_host/api/facedetection/setup/',
        data: FormData.fromMap({
          'image': MultipartFile.fromBytes(jpegBytes, filename: 'face.jpg'),
        }),
      );
    } on DioException catch (e) {
      throwApi(e);
    }
  }
}
