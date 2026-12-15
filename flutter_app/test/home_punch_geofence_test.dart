import 'package:flutter_test/flutter_test.dart';
import 'package:horilla_employee/features/home/models.dart';

void main() {
  Map<String, dynamic> homeJson({Map<String, dynamic>? geofence}) {
    return {
      'employee': {'name': 'Ada'},
      'punch': {'is_clocked_in': false, 'activities': []},
      'today': {'worked': '00:00:00', 'break': '00:00:00', 'overtime': '00:00:00'},
      'geofence': geofence ?? {'enabled': false},
    };
  }

  test('sends GPS when location_required even if company fence enabled is false', () {
    final home = MobileHome.fromJson(
      homeJson(
        geofence: {
          'enabled': false,
          'location_required': true,
          'geofences': [
            {
              'name': 'HQ',
              'latitude': 23.0,
              'longitude': 72.0,
              'radius_in_meters': 100,
              'unrestricted_out': false,
            },
          ],
        },
      ),
    );
    expect(home.geofenceEnabled, isTrue);
    expect(home.geofenceName, 'HQ');
    expect(home.geofenceLatitude, 23.0);
    expect(home.geofenceLongitude, 72.0);
    expect(home.geofenceRadiusMeters, 100);
  });

  test('falls back to enabled when location_required is absent', () {
    final on = MobileHome.fromJson(
      homeJson(
        geofence: {
          'enabled': true,
          'name': 'Office',
          'latitude': 1.0,
          'longitude': 2.0,
          'radius_in_meters': 50,
        },
      ),
    );
    expect(on.geofenceEnabled, isTrue);
    expect(on.geofenceName, 'Office');

    final off = MobileHome.fromJson(homeJson());
    expect(off.geofenceEnabled, isFalse);
  });

  test('does not send GPS when location_required is false', () {
    final home = MobileHome.fromJson(
      homeJson(
        geofence: {
          'enabled': true,
          'location_required': false,
          'latitude': 1.0,
          'longitude': 2.0,
          'radius_in_meters': 50,
        },
      ),
    );
    expect(home.geofenceEnabled, isFalse);
  });

  test('record-only sets geofenceEnforced false when location_enforced is false', () {
    final home = MobileHome.fromJson(
      homeJson(
        geofence: {
          'enabled': true,
          'location_required': true,
          'location_enforced': false,
          'geofences': [
            {
              'name': 'HQ',
              'latitude': 23.0,
              'longitude': 72.0,
              'radius_in_meters': 100,
              'mode': 'record',
            },
          ],
        },
      ),
    );
    expect(home.geofenceEnabled, isTrue);
    expect(home.geofenceEnforced, isFalse);
  });

  test('enforce mode sets geofenceEnforced true', () {
    final home = MobileHome.fromJson(
      homeJson(
        geofence: {
          'location_required': true,
          'location_enforced': true,
          'enabled': true,
          'latitude': 1.0,
          'longitude': 2.0,
          'radius_in_meters': 50,
        },
      ),
    );
    expect(home.geofenceEnforced, isTrue);
  });
}
