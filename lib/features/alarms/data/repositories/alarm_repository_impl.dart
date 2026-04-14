import 'package:hive_flutter/hive_flutter.dart';
import '../../domain/entities/alarm.dart';
import '../../domain/repositories/i_alarm_repository.dart';
import '../models/alarm_hive_model.dart';

/// Hive-backed implementation of [IAlarmRepository].
///
/// All alarms are stored in a single Hive box keyed by alarm id.
class AlarmRepositoryImpl implements IAlarmRepository {
  static const _boxName = 'alarms';

  Box<AlarmHiveModel> get _box => Hive.box<AlarmHiveModel>(_boxName);

  /// Call once during app init (after Hive.initFlutter).
  static Future<void> openBox() async {
    await Hive.openBox<AlarmHiveModel>(_boxName);
  }

  @override
  Future<List<Alarm>> getAll() async {
    return _box.values.map((m) => m.toDomain()).toList();
  }

  /// Synchronous read — only safe after [openBox] has completed.
  List<Alarm> getAllSync() {
    return _box.values.map((m) => m.toDomain()).toList();
  }

  @override
  Future<void> save(Alarm alarm) async {
    await _box.put(alarm.id, AlarmHiveModel.fromDomain(alarm));
  }

  @override
  Future<void> delete(String id) async {
    await _box.delete(id);
  }

  @override
  Future<void> saveAll(List<Alarm> alarms) async {
    await _box.clear();
    final entries = {for (final a in alarms) a.id: AlarmHiveModel.fromDomain(a)};
    await _box.putAll(entries);
  }
}
