import '../entities/alarm.dart';

/// Contract that every alarm data source must fulfil.
abstract class IAlarmRepository {
  /// Returns all saved alarms (order preserved).
  Future<List<Alarm>> getAll();

  /// Saves (insert or update) a single alarm.
  Future<void> save(Alarm alarm);

  /// Removes an alarm by [id].
  Future<void> delete(String id);

  /// Replaces the full list (used for reordering).
  Future<void> saveAll(List<Alarm> alarms);
}
