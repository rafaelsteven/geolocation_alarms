import 'package:hive_flutter/hive_flutter.dart';
import '../../domain/entities/alarm_settings.dart';

/// Hive-persisted version of [AlarmSettings].
/// Manual TypeAdapter — no code-generation required.
class AlarmSettingsHiveModel {
  double defaultRadiusMeters;
  bool sameRadiusForAll;
  String? sound;
  bool vibration;
  bool isOneTime;
  int triggerConsecutiveReadings;
  int locationIntervalSeconds;
  int snoozeDurationSeconds;

  AlarmSettingsHiveModel({
    required this.defaultRadiusMeters,
    required this.sameRadiusForAll,
    this.sound,
    required this.vibration,
    required this.isOneTime,
    required this.triggerConsecutiveReadings,
    required this.locationIntervalSeconds,
    required this.snoozeDurationSeconds,
  });

  factory AlarmSettingsHiveModel.fromDomain(AlarmSettings s) =>
      AlarmSettingsHiveModel(
        defaultRadiusMeters: s.defaultRadiusMeters,
        sameRadiusForAll: s.sameRadiusForAll,
        sound: s.sound,
        vibration: s.vibration,
        isOneTime: s.isOneTime,
        triggerConsecutiveReadings: s.triggerConsecutiveReadings,
        locationIntervalSeconds: s.locationIntervalSeconds,
        snoozeDurationSeconds: s.snoozeDurationSeconds,
      );

  AlarmSettings toDomain() => AlarmSettings(
        defaultRadiusMeters: defaultRadiusMeters,
        sameRadiusForAll: sameRadiusForAll,
        sound: sound,
        vibration: vibration,
        isOneTime: isOneTime,
        triggerConsecutiveReadings: triggerConsecutiveReadings,
        locationIntervalSeconds: locationIntervalSeconds,
        snoozeDurationSeconds: snoozeDurationSeconds,
      );
}

class AlarmSettingsHiveAdapter extends TypeAdapter<AlarmSettingsHiveModel> {
  @override
  final int typeId = 2;

  @override
  AlarmSettingsHiveModel read(BinaryReader reader) {
    final fields = reader.readMap();
    return AlarmSettingsHiveModel(
      defaultRadiusMeters: (fields[0] as num).toDouble(),
      sameRadiusForAll: fields[1] as bool,
      sound: fields[2] as String?,
      vibration: fields[3] as bool,
      isOneTime: fields[4] as bool,
      triggerConsecutiveReadings: (fields[5] as num).toInt(),
      locationIntervalSeconds: (fields[6] as num).toInt(),
      snoozeDurationSeconds: ((fields[7] ?? 120) as num).toInt(),
    );
  }

  @override
  void write(BinaryWriter writer, AlarmSettingsHiveModel obj) {
    writer.writeMap({
      0: obj.defaultRadiusMeters,
      1: obj.sameRadiusForAll,
      2: obj.sound,
      3: obj.vibration,
      4: obj.isOneTime,
      5: obj.triggerConsecutiveReadings,
      6: obj.locationIntervalSeconds,
      7: obj.snoozeDurationSeconds,
    });
  }
}
