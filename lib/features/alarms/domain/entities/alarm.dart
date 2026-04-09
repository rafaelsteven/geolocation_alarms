import 'alarm_stop.dart';
import 'alarm_settings.dart';

/// Unique identifier constants for Hive TypeAdapters.
/// Keep these in sync with the manual adapters in data/models/.
abstract class HiveTypeIds {
  static const int alarm = 0;
  static const int alarmStop = 1;
  static const int alarmSettings = 2;
}

/// Core domain entity representing a geofence alarm.
class Alarm {
  final String id;
  final String label;
  final List<AlarmStop> stops;
  final AlarmSettings settings;
  final bool isActive;

  const Alarm({
    required this.id,
    required this.label,
    required this.stops,
    required this.settings,
    this.isActive = false,
  });

  /// True when every stop has been triggered at least once.
  bool get allStopsTriggered => stops.isNotEmpty && stops.every((s) => s.isTriggered);

  /// Next pending stop (first non-triggered).
  AlarmStop? get nextPendingStop =>
      stops.cast<AlarmStop?>().firstWhere((s) => s != null && !s.isTriggered, orElse: () => null);

  List<AlarmStop> get pendingStops => stops.where((s) => !s.isTriggered).toList();

  Alarm copyWith({
    String? id,
    String? label,
    List<AlarmStop>? stops,
    AlarmSettings? settings,
    bool? isActive,
  }) {
    return Alarm(
      id: id ?? this.id,
      label: label ?? this.label,
      stops: stops ?? this.stops,
      settings: settings ?? this.settings,
      isActive: isActive ?? this.isActive,
    );
  }

  @override
  String toString() => 'Alarm(id: $id, label: $label, stops: ${stops.length}, active: $isActive)';
}
