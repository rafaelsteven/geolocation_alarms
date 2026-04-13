import 'dart:async';
import 'package:flutter/widgets.dart';
import 'package:flutter_background_service/flutter_background_service.dart';
import 'package:geolocator/geolocator.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../features/alarms/data/models/alarm_hive_model.dart';
import '../../features/alarms/data/models/alarm_settings_hive_model.dart';
import '../../features/alarms/data/models/alarm_stop_hive_model.dart';
import '../../features/alarms/data/repositories/alarm_repository_impl.dart';
import '../../features/alarms/domain/entities/alarm.dart';
import '../utils/distance_utils.dart';
import 'notification_service.dart';

/// Configures and controls the Flutter background service.
class BackgroundAlarmService {
  BackgroundAlarmService._();
  static final BackgroundAlarmService instance = BackgroundAlarmService._();

  final _service = FlutterBackgroundService();

  /// Called once at app start (in main()).
  Future<void> configure() async {
    await _service.configure(
      androidConfiguration: AndroidConfiguration(
        onStart: _onStart,
        autoStart: false,
        isForegroundMode: true,
        notificationChannelId: 'geo_alarm_bg_channel',
        initialNotificationTitle: 'GeoAlarm activo',
        initialNotificationContent: 'Monitoreando tu ubicación…',
        foregroundServiceNotificationId: 888,
        foregroundServiceTypes: [AndroidForegroundType.location],
      ),
      iosConfiguration: IosConfiguration(
        autoStart: false,
        onForeground: _onStart,
        onBackground: _onIosBackground,
      ),
    );
  }

  Future<void> start() async {
    try {
      final running = await _service.isRunning();
      if (!running) await _service.startService();
    } catch (e) {
      // Log but don't crash the app if the service fails to start
      debugPrint('[BackgroundAlarmService] start failed: $e');
    }
    // Flag for BootReceiver
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('has_active_alarms', true);
  }

  Future<void> stop() async {
    _service.invoke('stopService');
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('has_active_alarms', false);
  }

  Future<bool> get isRunning => _service.isRunning();

  /// Listen for alarm-triggered events from the bg isolate.
  Stream<Map<String, dynamic>?> get alarmTriggeredStream =>
      _service.on('alarm_triggered');

  /// Update the foreground notification text.
  void updateNotificationContent({required String title, String? content}) {
    _service.invoke('updateNotification', {
      'title': title,
      'content': content ?? 'Monitoring your location…',
    });
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Background isolate entry point
// ─────────────────────────────────────────────────────────────────────────────

@pragma('vm:entry-point')
void _onStart(ServiceInstance service) async {
  WidgetsFlutterBinding.ensureInitialized();

  // Init Hive in the background isolate
  await Hive.initFlutter();
  if (!Hive.isAdapterRegistered(0)) Hive.registerAdapter(AlarmHiveAdapter());
  if (!Hive.isAdapterRegistered(1)) Hive.registerAdapter(AlarmStopHiveAdapter());
  if (!Hive.isAdapterRegistered(2)) Hive.registerAdapter(AlarmSettingsHiveAdapter());
  await AlarmRepositoryImpl.openBox();

  // Init notifications in the background isolate
  await NotificationService.instance.init();

  final repo = AlarmRepositoryImpl();
  final tracker = TriggerTracker(requiredConsecutiveReadings: 2);

  // Snoozed stops: stopId → DateTime when snooze expires
  final Map<String, DateTime> snoozed = {};

  // ── Service commands ─────────────────────────────────────────────────────
  service.on('stopService').listen((_) => service.stopSelf());

  service.on('updateNotification').listen((data) async {
    if (service is AndroidServiceInstance) {
      await service.setForegroundNotificationInfo(
        title: data?['title'] ?? 'GeoAlarm Active',
        content: data?['content'] ?? 'Monitoring your location…',
      );
    }
  });

  service.on('snooze').listen((data) {
    final stopId = data?['stopId'] as String?;
    final secs = (data?['seconds'] as num?)?.toInt() ?? 120;
    if (stopId != null) {
      snoozed[stopId] = DateTime.now().add(Duration(seconds: secs));
    }
  });

  // ── Location polling timer ───────────────────────────────────────────────
  Timer.periodic(const Duration(seconds: 5), (_) async {
    try {
      // Keep alive on Android
      if (service is AndroidServiceInstance) {
        if (!(await service.isForegroundService())) return;
      }

      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      );

      final alarms = await repo.getAll();
      final activeAlarms = alarms.where((a) => a.isActive).toList();

      for (final alarm in activeAlarms) {
        for (final stop in alarm.pendingStops) {
          // Respect snooze
          final snoozeExpiry = snoozed[stop.id];
          if (snoozeExpiry != null && DateTime.now().isBefore(snoozeExpiry)) {
            continue;
          }

          final effectiveRadius = alarm.settings.sameRadiusForAll
              ? alarm.settings.defaultRadiusMeters
              : (stop.radiusMeters ?? alarm.settings.defaultRadiusMeters);

          final distanceM = DistanceUtils.distanceInMeters(
            pos.latitude, pos.longitude, stop.lat, stop.lng,
          );
          final isInside =
              DistanceUtils.isInsideRadius(distanceM, effectiveRadius);

          final shouldFire = tracker.record(
            alarmId: alarm.id,
            stopId: stop.id,
            isInside: isInside,
          );

          if (!shouldFire) continue;

          // Fire notification
          await NotificationService.instance
              .showAlarmNotification(alarm: alarm, stop: stop);

          // Notify main isolate (if alive)
          service.invoke('alarm_triggered', {
            'alarmId': alarm.id,
            'stopId': stop.id,
            'stopName': stop.name,
            'distance': distanceM.round(),
          });

          // Persist triggered state in this isolate's Hive
          await _markStopTriggered(repo, alarm, stop.id);
        }
      }

      // Find nearest pending stop and compute remaining distance
      double? nearestRemaining;
      String? nearestName;
      for (final alarm in activeAlarms) {
        for (final stop in alarm.pendingStops) {
          final d = DistanceUtils.distanceInMeters(
            pos.latitude, pos.longitude, stop.lat, stop.lng,
          );
          final radius = alarm.settings.sameRadiusForAll
              ? alarm.settings.defaultRadiusMeters
              : (stop.radiusMeters ?? alarm.settings.defaultRadiusMeters);
          final remaining = (d - radius).clamp(0.0, double.infinity);
          if (nearestRemaining == null || remaining < nearestRemaining) {
            nearestRemaining = remaining;
            nearestName = stop.name;
          }
        }
      }

      String notifContent;
      if (nearestRemaining != null && nearestName != null) {
        if (nearestRemaining < 30) {
          notifContent = '¡Llegando a $nearestName!';
        } else if (nearestRemaining >= 1000) {
          notifContent =
              '${(nearestRemaining / 1000).toStringAsFixed(1)} km para $nearestName';
        } else {
          notifContent = '${nearestRemaining.toInt()} m para $nearestName';
        }
      } else {
        final pendingCount =
            activeAlarms.expand((a) => a.pendingStops).length;
        notifContent = pendingCount == 1
            ? 'Vigilando 1 parada…'
            : 'Vigilando $pendingCount paradas…';
      }

      if (service is AndroidServiceInstance) {
        await service.setForegroundNotificationInfo(
          title: 'GeoAlarm activo',
          content: notifContent,
        );
      }
    } catch (_) {
      // Silently continue on location errors
    }
  });
}

Future<void> _markStopTriggered(
    AlarmRepositoryImpl repo, Alarm alarm, String stopId) async {
  final updatedStops = alarm.stops.map((s) {
    return s.id == stopId ? s.copyWith(isTriggered: true) : s;
  }).toList();

  final updated = alarm.copyWith(stops: updatedStops);
  // In one-time mode, deactivate if all stops are done
  final final_ = (updated.settings.isOneTime && updated.allStopsTriggered)
      ? updated.copyWith(isActive: false)
      : updated;

  await repo.save(final_);
}

@pragma('vm:entry-point')
Future<bool> _onIosBackground(ServiceInstance service) async {
  WidgetsFlutterBinding.ensureInitialized();
  return true;
}
