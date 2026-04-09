import 'package:flutter_test/flutter_test.dart';
import 'package:geolocation_alarms/core/utils/distance_utils.dart';

void main() {
  group('DistanceUtils.distanceInMeters', () {
    test('same point returns 0', () {
      final d = DistanceUtils.distanceInMeters(40.0, -3.0, 40.0, -3.0);
      expect(d, closeTo(0, 0.001));
    });

    test('Madrid → Alcalá de Henares ≈ 33 km', () {
      // Madrid: 40.4168, -3.7038 | Alcalá: 40.4820, -3.3650
      final d =
          DistanceUtils.distanceInMeters(40.4168, -3.7038, 40.4820, -3.3650);
      expect(d, greaterThan(27000));
      expect(d, lessThan(34000));
    });

    test('100 m north is roughly 100 m', () {
      // ~1° lat ≈ 111_000 m → 0.001° ≈ 111 m
      final d =
          DistanceUtils.distanceInMeters(40.0000, -3.0000, 40.0010, -3.0000);
      expect(d, greaterThan(80));
      expect(d, lessThan(130));
    });
  });

  group('DistanceUtils.isInsideRadius', () {
    test('returns true when inside', () {
      // 10 m away, radius 50 m
      final d =
          DistanceUtils.distanceInMeters(40.0000, -3.0000, 40.0001, -3.0000);
      expect(DistanceUtils.isInsideRadius(d, 50), isTrue);
    });

    test('returns false when outside', () {
      final d =
          DistanceUtils.distanceInMeters(40.0000, -3.0000, 40.0010, -3.0000);
      expect(DistanceUtils.isInsideRadius(d, 50), isFalse);
    });

    test('returns true exactly on the boundary', () {
      expect(DistanceUtils.isInsideRadius(500, 500), isTrue);
    });
  });

  group('TriggerTracker', () {
    test('does not fire on first reading', () {
      final tracker = TriggerTracker(requiredConsecutiveReadings: 3);
      expect(
        tracker.record(alarmId: 'a1', stopId: 's1', isInside: true),
        isFalse,
      );
    });

    test('fires exactly on N-th consecutive inside reading', () {
      final tracker = TriggerTracker(requiredConsecutiveReadings: 2);
      expect(tracker.record(alarmId: 'a1', stopId: 's1', isInside: true),
          isFalse);
      expect(tracker.record(alarmId: 'a1', stopId: 's1', isInside: true),
          isTrue);
    });

    test('resets counter after firing', () {
      final tracker = TriggerTracker(requiredConsecutiveReadings: 2);
      tracker.record(alarmId: 'a1', stopId: 's1', isInside: true);
      tracker.record(alarmId: 'a1', stopId: 's1', isInside: true); // fires
      // After reset, needs N more readings again
      expect(tracker.record(alarmId: 'a1', stopId: 's1', isInside: true),
          isFalse);
      expect(tracker.record(alarmId: 'a1', stopId: 's1', isInside: true),
          isTrue);
    });

    test('outside reading breaks consecutive streak', () {
      final tracker = TriggerTracker(requiredConsecutiveReadings: 3);
      tracker.record(alarmId: 'a1', stopId: 's1', isInside: true);
      tracker.record(alarmId: 'a1', stopId: 's1', isInside: true);
      tracker.record(alarmId: 'a1', stopId: 's1', isInside: false); // break
      expect(tracker.record(alarmId: 'a1', stopId: 's1', isInside: true),
          isFalse);
    });

    test('different stops tracked independently', () {
      final tracker = TriggerTracker(requiredConsecutiveReadings: 2);
      // s1 gets 1 reading, s2 gets 2 (should fire on s2 but not s1)
      tracker.record(alarmId: 'a1', stopId: 's1', isInside: true);
      tracker.record(alarmId: 'a1', stopId: 's2', isInside: true);
      expect(tracker.record(alarmId: 'a1', stopId: 's2', isInside: true),
          isTrue);
      expect(tracker.record(alarmId: 'a1', stopId: 's1', isInside: true),
          isTrue);
    });

    test('resetStop clears state for that stop only', () {
      final tracker = TriggerTracker(requiredConsecutiveReadings: 2);
      tracker.record(alarmId: 'a1', stopId: 's1', isInside: true);
      tracker.reset(alarmId: 'a1', stopId: 's1');
      // Back to 0 — first reading won't fire
      expect(tracker.record(alarmId: 'a1', stopId: 's1', isInside: true),
          isFalse);
    });
  });
}
