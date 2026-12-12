/// Live API smoke: login → home → work-site → punch toggle.
///
/// On Windows, `*.localhost` may not resolve for Dart sockets (browsers do).
/// Point [API_BASE_URL] at loopback and pass [TENANT_HOST] so multitenant
/// routing still sees the tenant Host header:
///
/// ```
/// flutter test test/mobile_startup_api_smoke_test.dart ^
///   --dart-define=API_BASE_URL=http://127.0.0.1:8000/api/v1 ^
///   --dart-define=TENANT_HOST=demo.localhost ^
///   --dart-define=TEST_USERNAME=demo@employee.com ^
///   --dart-define=TEST_PASSWORD=Demo@12345
/// ```
library;

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:horilla_employee/core/config.dart';
import 'package:horilla_employee/features/directory/directory_repository.dart';
import 'package:horilla_employee/features/home/home_repository.dart';
import 'package:integration_test/integration_test.dart';

const _username = String.fromEnvironment('TEST_USERNAME');
const _password = String.fromEnvironment('TEST_PASSWORD');
const _tenantHost = String.fromEnvironment('TENANT_HOST');

Dio _buildDio() {
  final headers = <String, dynamic>{
    'Content-Type': 'application/json',
    'Accept': 'application/json',
  };
  if (_tenantHost.isNotEmpty) {
    headers['Host'] = _tenantHost;
  }
  return Dio(
    BaseOptions(
      baseUrl: AppConfig.apiBaseUrl,
      connectTimeout: const Duration(seconds: 20),
      receiveTimeout: const Duration(seconds: 30),
      headers: headers,
    ),
  );
}

Future<void> _login(Dio dio) async {
  final response = await dio.post(
    '/auth/login/',
    data: {'username': _username, 'password': _password},
  );
  expect(response.statusCode, 200, reason: 'login failed: ${response.data}');
  final data = response.data as Map<String, dynamic>;
  dio.options.headers['Authorization'] = 'Bearer ${data['access']}';
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  late Dio dio;
  late HomeRepository homeRepo;
  late DirectoryRepository directoryRepo;

  setUpAll(() async {
    if (_username.isEmpty || _password.isEmpty) {
      fail(
        'Pass --dart-define=TEST_USERNAME and --dart-define=TEST_PASSWORD.',
      );
    }
    // ignore: avoid_print
    print('API_BASE_URL=${AppConfig.apiBaseUrl}');
    dio = _buildDio();
    await _login(dio);
    homeRepo = HomeRepository(dio);
    directoryRepo = DirectoryRepository(dio);
  });

  test('login reaches home payload', () async {
    final home = await homeRepo.fetchHome();
    expect(home.employeeName.trim(), isNotEmpty);
    // ignore: avoid_print
    print(
      'home employee=${home.employeeName} clocked_in=${home.isClockedIn} '
      'geofence=${home.geofenceEnabled}',
    );
  });

  test('work-site endpoint responds', () async {
    final site = await directoryRepo.fetchMyWorkSite();
    // Site may be unconfigured; the call must not 500.
    // ignore: avoid_print
    print(
      'work_site configured=${site.isConfigured} name=${site.name} '
      'kind=${site.kind}',
    );
  });

  test('punch toggle clock-in then clock-out when geofence allows', () async {
    final before = await homeRepo.fetchHome();
    if (before.geofenceEnabled) {
      // ignore: avoid_print
      print('skip punch: geofence requires GPS on this tenant');
      return;
    }

    if (!before.isClockedIn) {
      await homeRepo.clockIn(sendLocation: false);
    }
    final mid = await homeRepo.fetchHome();
    expect(mid.isClockedIn, isTrue);

    await homeRepo.clockOut(sendLocation: false);
    final after = await homeRepo.fetchHome();
    expect(after.isClockedIn, isFalse);
    // ignore: avoid_print
    print('punch toggle ok');
  });
}
