import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';

import '../../core/api/api_exception.dart';
import '../../core/api/dio_client.dart';
import 'models.dart';

final homeRepositoryProvider = Provider<HomeRepository>((ref) {
  return HomeRepository(ref.watch(dioProvider));
});

class HomeRepository {
  HomeRepository(Dio dio) : _dio = dio;

  final Dio _dio;

  Future<MobileHome> fetchHome() async {
    try {
      final response = await _dio.get('/mobile/home/');
      return MobileHome.fromJson(response.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throwApi(e);
    }
  }

  Future<void> clockIn({
    required bool sendLocation,
    double? latitude,
    double? longitude,
  }) async {
    await _punch(
      '/attendance/clock-in/',
      sendLocation: sendLocation,
      latitude: latitude,
      longitude: longitude,
    );
  }

  Future<void> clockOut({
    required bool sendLocation,
    double? latitude,
    double? longitude,
  }) async {
    await _punch(
      '/attendance/clock-out/',
      sendLocation: sendLocation,
      latitude: latitude,
      longitude: longitude,
    );
  }

  Future<void> _punch(
    String path, {
    required bool sendLocation,
    double? latitude,
    double? longitude,
  }) async {
    Map<String, dynamic> body = {};
    if (latitude != null && longitude != null) {
      body = {'latitude': latitude, 'longitude': longitude};
    } else if (sendLocation) {
      body = await _currentLocationBody();
    }
    try {
      final response = await _dio.post(path, data: body);
      final data = response.data;
      if (data is Map) {
        final error = data['error'];
        if (error is String && error.trim().isNotEmpty) {
          throw ApiException(error.trim());
        }
      }
    } on DioException catch (e) {
      throwApi(e);
    }
  }

  Future<Map<String, dynamic>> _currentLocationBody() async {
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      throw Exception('Location permission is required for check-in at this company.');
    }

    final enabled = await Geolocator.isLocationServiceEnabled();
    if (!enabled) {
      throw Exception('Please enable GPS to check in.');
    }

    final position = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: Duration(seconds: 15),
      ),
    );
    return {
      'latitude': position.latitude,
      'longitude': position.longitude,
    };
  }
}
