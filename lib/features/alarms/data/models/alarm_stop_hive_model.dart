import 'package:hive_flutter/hive_flutter.dart';
import '../../domain/entities/alarm_stop.dart';

/// Hive-persisted version of [AlarmStop].
/// Manual TypeAdapter — no code-generation required.
class AlarmStopHiveModel {
  String id;
  String name;
  double lat;
  double lng;
  double? radiusMeters;
  bool isTriggered;

  AlarmStopHiveModel({
    required this.id,
    required this.name,
    required this.lat,
    required this.lng,
    this.radiusMeters,
    this.isTriggered = false,
  });

  factory AlarmStopHiveModel.fromDomain(AlarmStop s) => AlarmStopHiveModel(
        id: s.id,
        name: s.name,
        lat: s.lat,
        lng: s.lng,
        radiusMeters: s.radiusMeters,
        isTriggered: s.isTriggered,
      );

  AlarmStop toDomain() => AlarmStop(
        id: id,
        name: name,
        lat: lat,
        lng: lng,
        radiusMeters: radiusMeters,
        isTriggered: isTriggered,
      );
}

class AlarmStopHiveAdapter extends TypeAdapter<AlarmStopHiveModel> {
  @override
  final int typeId = 1;

  @override
  AlarmStopHiveModel read(BinaryReader reader) {
    final fields = reader.readMap();
    return AlarmStopHiveModel(
      id: fields[0] as String,
      name: fields[1] as String,
      lat: (fields[2] as num).toDouble(),
      lng: (fields[3] as num).toDouble(),
      radiusMeters: (fields[4] as num?)?.toDouble(),
      isTriggered: fields[5] as bool? ?? false,
    );
  }

  @override
  void write(BinaryWriter writer, AlarmStopHiveModel obj) {
    writer.writeMap({
      0: obj.id,
      1: obj.name,
      2: obj.lat,
      3: obj.lng,
      4: obj.radiusMeters,
      5: obj.isTriggered,
    });
  }
}
