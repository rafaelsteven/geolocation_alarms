import 'package:hive_flutter/hive_flutter.dart';
import '../../domain/entities/alarm.dart';
import 'alarm_settings_hive_model.dart';
import 'alarm_stop_hive_model.dart';

/// Hive-persisted version of [Alarm].
/// Manual TypeAdapter — no code-generation required.
class AlarmHiveModel {
  String id;
  String label;
  List<AlarmStopHiveModel> stops;
  AlarmSettingsHiveModel settings;
  bool isActive;

  AlarmHiveModel({
    required this.id,
    required this.label,
    required this.stops,
    required this.settings,
    this.isActive = false,
  });

  factory AlarmHiveModel.fromDomain(Alarm a) => AlarmHiveModel(
        id: a.id,
        label: a.label,
        stops: a.stops.map(AlarmStopHiveModel.fromDomain).toList(),
        settings: AlarmSettingsHiveModel.fromDomain(a.settings),
        isActive: a.isActive,
      );

  Alarm toDomain() => Alarm(
        id: id,
        label: label,
        stops: stops.map((s) => s.toDomain()).toList(),
        settings: settings.toDomain(),
        isActive: isActive,
      );
}

class AlarmHiveAdapter extends TypeAdapter<AlarmHiveModel> {
  @override
  final int typeId = 0;

  @override
  AlarmHiveModel read(BinaryReader reader) {
    final fields = reader.readMap();
    return AlarmHiveModel(
      id: fields[0] as String,
      label: fields[1] as String,
      stops: (fields[2] as List)
          .map((e) => e as AlarmStopHiveModel)
          .toList(),
      settings: fields[3] as AlarmSettingsHiveModel,
      isActive: fields[4] as bool? ?? false,
    );
  }

  @override
  void write(BinaryWriter writer, AlarmHiveModel obj) {
    writer.writeMap({
      0: obj.id,
      1: obj.label,
      2: obj.stops,
      3: obj.settings,
      4: obj.isActive,
    });
  }
}
