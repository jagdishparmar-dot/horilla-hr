/// Pure geofence helpers for the punch confirm screen.
library;

import 'package:geolocator/geolocator.dart';

import '../home/models.dart';

class PunchCoordinates {
  const PunchCoordinates({required this.latitude, required this.longitude});

  final double latitude;
  final double longitude;
}

class FencePosition {
  const FencePosition({
    required this.distanceFromCentre,
    required this.radius,
    this.siteName,
  });

  final double distanceFromCentre;
  final double radius;
  final String? siteName;

  bool get isInside => distanceFromCentre <= radius;

  double get metresOutside => isInside ? 0 : distanceFromCentre - radius;

  String get description {
    if (isInside) {
      final named = siteName;
      return named == null || named.isEmpty
          ? 'Inside the fence · ${formatDistance(radius - distanceFromCentre)} from its edge'
          : 'Inside $named · ${formatDistance(radius - distanceFromCentre)} from its edge';
    }
    final named = siteName;
    return named == null || named.isEmpty
        ? '${formatDistance(metresOutside)} outside the fence'
        : '${formatDistance(metresOutside)} from $named';
  }
}

String formatDistance(double metres) {
  final m = metres < 0 ? 0.0 : metres;
  if (m < 1000) return '${m.round()} m';
  if (m < 10000) return '${(m / 1000).toStringAsFixed(1)} km';
  return '${(m / 1000).round()} km';
}

FencePosition? evaluateFence({
  required MobileHome home,
  required double latitude,
  required double longitude,
}) {
  final lat = home.geofenceLatitude;
  final lng = home.geofenceLongitude;
  final radius = home.geofenceRadiusMeters;
  if (!home.geofenceEnabled ||
      lat == null ||
      lng == null ||
      radius == null ||
      radius <= 0) {
    return null;
  }
  final distance = Geolocator.distanceBetween(latitude, longitude, lat, lng);
  return FencePosition(
    distanceFromCentre: distance,
    radius: radius.toDouble(),
    siteName: home.geofenceName,
  );
}

class PunchPreparation {
  const PunchPreparation({
    required this.isClockingIn,
    required this.home,
    this.coordinates,
    this.fence,
    this.locationFailure,
  });

  final bool isClockingIn;
  final MobileHome home;
  final PunchCoordinates? coordinates;
  final FencePosition? fence;
  final String? locationFailure;

  bool get canSubmit {
    if (locationFailure != null) return false;
    if (fence == null) return true;
    // Record-only: capture GPS but do not block outside the radius.
    if (!home.geofenceEnforced) return true;
    return fence!.isInside;
  }

  String? get blockedReason {
    if (locationFailure != null) return locationFailure;
    if (home.geofenceEnforced && fence != null && !fence!.isInside) {
      final action = isClockingIn ? 'in' : 'out';
      return 'You are ${formatDistance(fence!.metresOutside)} outside your '
          'workplace. Move closer to clock $action.';
    }
    return null;
  }
}

/// "1h 05m" / "45m" from H:M:S or seconds.
String formatHmFromHms(String? hms) {
  final seconds = parseHmsSeconds(hms);
  if (seconds == null) return '—';
  final h = seconds ~/ 3600;
  final m = (seconds % 3600) ~/ 60;
  if (h > 0) return '${h}h ${m.toString().padLeft(2, '0')}m';
  return '${m}m';
}

String formatShortFromHms(String? hms) {
  final seconds = parseHmsSeconds(hms);
  if (seconds == null) return '—';
  final h = seconds ~/ 3600;
  final m = (seconds % 3600) ~/ 60;
  if (h > 0) return '${h}h ${m}m';
  return '${m}m';
}

int? parseHmsSeconds(String? raw) {
  if (raw == null || raw.isEmpty) return null;
  final parts = raw.split(':');
  if (parts.length < 2) return null;
  final h = int.tryParse(parts[0]);
  final m = int.tryParse(parts[1]);
  final s = parts.length > 2 ? int.tryParse(parts[2]) ?? 0 : 0;
  if (h == null || m == null) return null;
  return h * 3600 + m * 60 + s;
}
