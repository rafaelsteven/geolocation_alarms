import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../../domain/entities/alarm.dart';
import '../../domain/entities/alarm_settings.dart';
import '../../domain/entities/alarm_stop.dart';

const _uuid = Uuid();

// ── State model ───────────────────────────────────────────────────────────────

class EditAlarmState {
  final String id;
  final String label;
  final List<AlarmStop> stops;
  final AlarmSettings settings;
  final bool isSaving;

  const EditAlarmState({
    required this.id,
    required this.label,
    required this.stops,
    required this.settings,
    this.isSaving = false,
  });

  EditAlarmState copyWith({
    String? id,
    String? label,
    List<AlarmStop>? stops,
    AlarmSettings? settings,
    bool? isSaving,
  }) =>
      EditAlarmState(
        id: id ?? this.id,
        label: label ?? this.label,
        stops: stops ?? this.stops,
        settings: settings ?? this.settings,
        isSaving: isSaving ?? this.isSaving,
      );

  Alarm toAlarm() => Alarm(
        id: id,
        label: label,
        stops: stops,
        settings: settings,
      );
}

// ── Notifier ──────────────────────────────────────────────────────────────────

class EditAlarmNotifier extends Notifier<EditAlarmState> {
  @override
  EditAlarmState build() => EditAlarmState(
        id: _uuid.v4(),
        label: '',
        stops: const [],
        settings: const AlarmSettings(),
      );

  /// Populate with an existing alarm (for editing).
  void load(Alarm alarm) {
    state = EditAlarmState(
      id: alarm.id,
      label: alarm.label,
      stops: List<AlarmStop>.from(alarm.stops),
      settings: alarm.settings,
    );
  }

  void reset() {
    state = EditAlarmState(
      id: _uuid.v4(),
      label: '',
      stops: const [],
      settings: const AlarmSettings(),
    );
  }

  // ── Label ──────────────────────────────────────────────────────────────────
  void setLabel(String value) => state = state.copyWith(label: value);

  // ── Settings ───────────────────────────────────────────────────────────────
  void setRadius(double metres) =>
      state = state.copyWith(
        settings: state.settings.copyWith(defaultRadiusMeters: metres),
      );

  void setSameRadiusForAll(bool value) =>
      state = state.copyWith(
        settings: state.settings.copyWith(sameRadiusForAll: value),
      );

  void setOneTime(bool value) =>
      state = state.copyWith(
        settings: state.settings.copyWith(isOneTime: value),
      );

  void setVibration(bool value) =>
      state = state.copyWith(
        settings: state.settings.copyWith(vibration: value),
      );

  void setSound(String? soundName) =>
      state = state.copyWith(
        settings: state.settings.copyWith(
          sound: soundName,
          clearSound: soundName == null,
        ),
      );

  // ── Stops ──────────────────────────────────────────────────────────────────
  void addStop(AlarmStop stop) {
    final updated = List<AlarmStop>.from(state.stops)..add(stop);
    state = state.copyWith(stops: updated);
  }

  void removeStop(String stopId) {
    final updated = state.stops.where((s) => s.id != stopId).toList();
    state = state.copyWith(stops: updated);
  }

  void updateStop(AlarmStop stop) {
    final updated =
        state.stops.map((s) => s.id == stop.id ? stop : s).toList();
    state = state.copyWith(stops: updated);
  }

  void reorderStops(int oldIndex, int newIndex) {
    final stops = List<AlarmStop>.from(state.stops);
    if (newIndex > oldIndex) newIndex--;
    final item = stops.removeAt(oldIndex);
    stops.insert(newIndex, item);
    state = state.copyWith(stops: stops);
  }

  void setSaving(bool value) => state = state.copyWith(isSaving: value);
}

final editAlarmProvider =
    NotifierProvider<EditAlarmNotifier, EditAlarmState>(
  EditAlarmNotifier.new,
);
