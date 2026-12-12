/// Prepare location + submit punch for the confirm screen.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';

import '../../core/api/dio_client.dart';
import '../attendance/attendance_provider.dart';
import '../home/home_provider.dart';
import '../home/home_repository.dart';
import '../home/models.dart';
import 'punch_models.dart';

final punchControllerProvider = Provider<PunchController>((ref) {
  return PunchController(ref);
});

class PunchController {
  PunchController(this._ref);

  final Ref _ref;

  Future<PunchPreparation> prepare({
    required bool isClockingIn,
    required MobileHome home,
  }) async {
    // Refresh home so fence / clocked state is current.
    MobileHome current = home;
    try {
      current = await _ref.read(homeRepositoryProvider).fetchHome();
    } catch (_) {}

    if (!current.geofenceEnabled) {
      return PunchPreparation(isClockingIn: isClockingIn, home: current);
    }

    try {
      final coords = await _currentCoordinates();
      return PunchPreparation(
        isClockingIn: isClockingIn,
        home: current,
        coordinates: coords,
        fence: evaluateFence(
          home: current,
          latitude: coords.latitude,
          longitude: coords.longitude,
        ),
      );
    } catch (e) {
      return PunchPreparation(
        isClockingIn: isClockingIn,
        home: current,
        locationFailure: userFacingError(e),
      );
    }
  }

  Future<void> submit(PunchPreparation preparation) async {
    final repo = _ref.read(homeRepositoryProvider);
    final sendLocation = preparation.home.geofenceEnabled;
    final lat = preparation.coordinates?.latitude;
    final lng = preparation.coordinates?.longitude;
    try {
      if (preparation.isClockingIn) {
        await repo.clockIn(
          sendLocation: sendLocation,
          latitude: lat,
          longitude: lng,
        );
      } else {
        await repo.clockOut(
          sendLocation: sendLocation,
          latitude: lat,
          longitude: lng,
        );
      }
    } catch (e) {
      final message = userFacingError(e);
      // Server quirk: checkout may save then report "Already clocked-out".
      if (!preparation.isClockingIn &&
          message.toLowerCase().contains('already clocked') &&
          !await _stillClockedIn()) {
        // Treat as success.
      } else {
        rethrow;
      }
    }
    _ref.invalidate(mobileHomeProvider);
    _ref.invalidate(punchFenceProvider);
    invalidateAttendance(_ref);
  }

  Future<bool> _stillClockedIn() async {
    try {
      final home = await _ref.read(homeRepositoryProvider).fetchHome();
      return home.isClockedIn;
    } catch (_) {
      return true;
    }
  }

  Future<PunchCoordinates> _currentCoordinates() async {
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      throw Exception(
        'Location permission is required to punch at this site.',
      );
    }
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw Exception('Turn on GPS to punch at this site.');
    }
    final position = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: Duration(seconds: 15),
      ),
    );
    return PunchCoordinates(
      latitude: position.latitude,
      longitude: position.longitude,
    );
  }
}
