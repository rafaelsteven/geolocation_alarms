import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/services/background_alarm_service.dart';
import '../../data/repositories/alarm_repository_impl.dart';
import '../../domain/entities/alarm.dart';

// ── Repository provider ──────────────────────────────────────────────────────

final alarmRepositoryProvider = Provider<AlarmRepositoryImpl>(
  (ref) => AlarmRepositoryImpl(),
);

// ── Alarm list notifier ──────────────────────────────────────────────────────

class AlarmListNotifier extends AsyncNotifier<List<Alarm>> {
  @override
  Future<List<Alarm>> build() async {
    _listenToBackgroundTriggers();
    return ref.read(alarmRepositoryProvider).getAll();
  }

  /// Reload from Hive (e.g. after background service marks a stop triggered).
  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(
      () => ref.read(alarmRepositoryProvider).getAll(),
    );
  }

  Future<void> add(Alarm alarm) async {
    await ref.read(alarmRepositoryProvider).save(alarm);
    await refresh();
  }

  Future<void> updateAlarm(Alarm alarm) async {
    await ref.read(alarmRepositoryProvider).save(alarm);
    await refresh();
  }

  Future<void> delete(String id) async {
    await ref.read(alarmRepositoryProvider).delete(id);
    await _syncBackgroundService(); // stop service if deleted alarm was the active one
    await refresh();
  }

  /// Toggle active state. Only one alarm can be active at a time.
  Future<void> toggleActive(String id) async {
    final alarms = state.value ?? [];
    final alarm = alarms.firstWhere((a) => a.id == id);
    final isActivating = !alarm.isActive;

    // Deactivate all other alarms when activating one
    if (isActivating) {
      for (final a in alarms) {
        if (a.id != id && a.isActive) {
          await ref.read(alarmRepositoryProvider).save(a.copyWith(isActive: false));
        }
      }
    }

    final updated = alarm.copyWith(isActive: isActivating);
    // Reset triggered stops when re-activating
    final withResetStops = isActivating
        ? updated.copyWith(
            stops: updated.stops
                .map((s) => s.copyWith(isTriggered: false))
                .toList(),
          )
        : updated;
    await ref.read(alarmRepositoryProvider).save(withResetStops);

    await _syncBackgroundService();
    await refresh();
  }

  /// Reorder alarms list.
  Future<void> reorder(int oldIndex, int newIndex) async {
    final alarms = List<Alarm>.from(state.value ?? []);
    if (newIndex > oldIndex) newIndex--;
    final item = alarms.removeAt(oldIndex);
    alarms.insert(newIndex, item);
    await ref.read(alarmRepositoryProvider).saveAll(alarms);
    state = AsyncData(alarms);
  }

  Future<void> _syncBackgroundService() async {
    if (kIsWeb) return;
    final alarms = await ref.read(alarmRepositoryProvider).getAll();
    final hasActive = alarms.any((a) => a.isActive);
    if (hasActive) {
      await BackgroundAlarmService.instance.start();
    } else {
      await BackgroundAlarmService.instance.stop();
    }
  }

  void _listenToBackgroundTriggers() {
    if (kIsWeb) return;
    BackgroundAlarmService.instance.alarmTriggeredStream.listen((data) {
      if (data == null) return;
      // Refresh list so UI reflects the triggered stop
      refresh();
      // Show in-app ringing page is handled via [alarmTriggeredProvider]
    }).onError((_) {});
  }
}

final alarmListProvider =
    AsyncNotifierProvider<AlarmListNotifier, List<Alarm>>(
  AlarmListNotifier.new,
);

// ── Background trigger stream ─────────────────────────────────────────────────

/// Emits the latest alarm-triggered event from the background service.
final alarmTriggeredProvider = StreamProvider<Map<String, dynamic>>((ref) {
  if (kIsWeb) return const Stream.empty();
  return BackgroundAlarmService.instance.alarmTriggeredStream
      .where((d) => d != null)
      .map((d) => d!);
});
