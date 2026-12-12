import 'package:flutter_test/flutter_test.dart';
import 'package:horilla_employee/features/auth/models.dart';

void main() {
  test('Capabilities.isManager for manager and hrexec', () {
    expect(Capabilities.fromJson({'role': 'manager'}).isManager, isTrue);
    expect(Capabilities.fromJson({'role': 'hrexec'}).isManager, isTrue);
    expect(Capabilities.fromJson({'role': 'employee'}).isManager, isFalse);
  });

  test('AuthSession parses capabilities from login json', () {
    final session = AuthSession.fromLoginJson({
      'employee': {'id': 7, 'full_name': 'Pat'},
      'capabilities': {
        'role': 'manager',
        'permissions': {'view_team': true},
        'features': {'leave': true},
      },
    });
    expect(session.isManager, isTrue);
    expect(session.employeeId, 7);
    expect(session.capabilities.can('view_team'), isTrue);
  });

  test('AuthSession parses face_detection from login json', () {
    final session = AuthSession.fromLoginJson({
      'employee': {'id': 1, 'full_name': 'Pat'},
      'face_detection': true,
      'face_detection_image': '/media/face.jpg',
    });
    expect(session.faceDetectionEnabled, isTrue);
    expect(session.faceDetectionImageUrl, '/media/face.jpg');
  });
}
