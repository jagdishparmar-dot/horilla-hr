import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:horilla_employee/features/auth/app_lock.dart';
import 'package:local_auth_platform_interface/local_auth_platform_interface.dart';

/// Device looks supported but auth always fails — keeps the lock screen up.
class _FailingLocalAuth extends LocalAuthPlatform {
  @override
  Future<bool> isDeviceSupported() async => true;

  @override
  Future<bool> deviceSupportsBiometrics() async => true;

  @override
  Future<List<BiometricType>> getEnrolledBiometrics() async =>
      [BiometricType.fingerprint];

  @override
  Future<bool> stopAuthentication() async => true;

  @override
  Future<bool> authenticate({
    required String localizedReason,
    required Iterable<AuthMessages> authMessages,
    AuthenticationOptions options = const AuthenticationOptions(),
  }) async =>
      false;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({
      'horilla_app_lock': 'true',
    });
    LocalAuthPlatform.instance = _FailingLocalAuth();
  });

  testWidgets('backgrounding with app lock enabled shows lock screen', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appLockSessionProvider.overrideWith((ref) => true),
        ],
        child: const MaterialApp(
          home: AppLockGate(
            child: Scaffold(body: Text('Unlocked shell')),
          ),
        ),
      ),
    );

    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text('Unlocked shell'), findsOneWidget);
    expect(find.text('ClockMe is locked'), findsNothing);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();
    // Lock screen auto-prompts; failing auth should leave the gate locked.
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('ClockMe is locked'), findsOneWidget);
    expect(find.text('Unlocked shell'), findsNothing);
  });
}
