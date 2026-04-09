import 'dart:math';

/// Pure distance / geofence utilities.
abstract class DistanceUtils {
  static const double _earthRadiusMeters = 6371000;

  /// Haversine distance in metres between two lat/lng points.
  static double distanceInMeters(
    double lat1,
    double lng1,
    double lat2,
    double lng2,
  ) {
    final dLat = _toRad(lat2 - lat1);
    final dLng = _toRad(lng2 - lng1);
    final a = sin(dLat / 2) * sin(dLat / 2) +
        cos(_toRad(lat1)) * cos(_toRad(lat2)) * sin(dLng / 2) * sin(dLng / 2);
    final c = 2 * atan2(sqrt(a), sqrt(1 - a));
    return _earthRadiusMeters * c;
  }

  static double _toRad(double deg) => deg * (pi / 180);

  /// Returns true when [distanceMeters] ≤ [radiusMeters].
  static bool isInsideRadius(double distanceMeters, double radiusMeters) =>
      distanceMeters <= radiusMeters;
}

/// Tracks consecutive "inside-radius" readings per (alarmId, stopId) pair
/// to prevent false positives.
class TriggerTracker {
  final int requiredConsecutiveReadings;

  // Key: "$alarmId|$stopId" → consecutive inside-radius count
  final Map<String, int> _counts = {};

  TriggerTracker({this.requiredConsecutiveReadings = 2});

  /// Records a reading. Returns true when the trigger threshold is reached
  /// (i.e. this is the reading that causes the alarm to fire).
  bool record({
    required String alarmId,
    required String stopId,
    required bool isInside,
  }) {
    final key = '$alarmId|$stopId';
    if (!isInside) {
      _counts[key] = 0;
      return false;
    }
    _counts[key] = (_counts[key] ?? 0) + 1;
    final count = _counts[key]!;
    if (count == requiredConsecutiveReadings) {
      // Reset so it doesn't keep firing on subsequent reads
      _counts[key] = 0;
      return true;
    }
    return false;
  }

  /// Clears state for a specific stop (e.g. after snooze expires).
  void reset({required String alarmId, required String stopId}) {
    _counts.remove('$alarmId|$stopId');
  }

  /// Clears all state.
  void resetAll() => _counts.clear();
}
