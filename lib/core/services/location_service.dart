import 'package:geolocator/geolocator.dart';

/// Thin wrapper around geolocator for easy testing and mocking.
class LocationService {
  LocationService._();
  static final LocationService instance = LocationService._();

  /// Returns the current position with high accuracy.
  Future<Position> getCurrentPosition() async {
    return Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
      ),
    );
  }

  /// Continuous stream suitable for background monitoring.
  ///
  /// [distanceFilter] metres of movement before a new event is emitted.
  Stream<Position> positionStream({
    int distanceFilter = 30,
    LocationAccuracy accuracy = LocationAccuracy.high,
  }) {
    return Geolocator.getPositionStream(
      locationSettings: LocationSettings(
        accuracy: accuracy,
        distanceFilter: distanceFilter,
      ),
    );
  }

  /// Quick service-enabled check.
  Future<bool> isServiceEnabled() => Geolocator.isLocationServiceEnabled();
}
