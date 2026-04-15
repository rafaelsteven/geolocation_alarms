import 'dart:async';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import '../../features/alarms/domain/entities/alarm.dart';
import '../../features/alarms/domain/entities/alarm_stop.dart';

/// Notification channel / id constants.
abstract class _N {
  static const alarmChannelId = 'geo_alarm_channel';
  static const alarmChannelName = 'GeoAlarm Alerts';
  static const alarmNotifId = 1001;
}

/// Handles all flutter_local_notifications interactions.
class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  final _plugin = FlutterLocalNotificationsPlugin();

  // Called once in main() and once in the bg isolate's onStart.
  Future<void> init() async {
    tz_data.initializeTimeZones();

    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    const ios = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );
    await _plugin.initialize(
      const InitializationSettings(android: android, iOS: ios),
      onDidReceiveNotificationResponse: _onNotificationResponse,
      onDidReceiveBackgroundNotificationResponse: _onBgNotificationResponse,
    );

    final androidImpl = _plugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();

    // Alarm trigger channel (max importance — plays sound, shows on lock screen)
    await androidImpl?.createNotificationChannel(
      const AndroidNotificationChannel(
        _N.alarmChannelId,
        _N.alarmChannelName,
        description: 'Fired when you arrive at a geofence stop',
        importance: Importance.max,
        playSound: true,
        enableVibration: true,
      ),
    );

    // Background service channel
    await androidImpl?.createNotificationChannel(
      const AndroidNotificationChannel(
        'geo_alarm_bg_channel',
        'GeoAlarm Servicio',
        description: 'Monitoreo de ubicación en segundo plano',
        importance: Importance.defaultImportance,
        playSound: false,
        enableVibration: false,
        showBadge: false,
      ),
    );
  }

  Future<void> requestPermission() async {
    await _plugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.requestNotificationsPermission();
    await _plugin
        .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin>()
        ?.requestPermissions(alert: true, badge: true, sound: true);
  }

  /// Returns notification launch details if the app was opened from a notification.
  Future<NotificationAppLaunchDetails?> getLaunchDetails() async {
    return _plugin.getNotificationAppLaunchDetails();
  }

  /// Shows the full-screen alarm notification when a stop is triggered.
  Future<void> showAlarmNotification({
    required Alarm alarm,
    required AlarmStop stop,
  }) async {
    final androidDetails = AndroidNotificationDetails(
      _N.alarmChannelId,
      _N.alarmChannelName,
      channelDescription: 'GeoAlarm arrival alert',
      importance: Importance.max,
      priority: Priority.max,
      fullScreenIntent: true,
      category: AndroidNotificationCategory.alarm,
      visibility: NotificationVisibility.public,
      // Auto-dismiss once the ringing page opens
      autoCancel: true,
      ongoing: false,
      // No action buttons — the ringing page handles interaction
    );

    const iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentSound: true,
      presentBadge: false,
      interruptionLevel: InterruptionLevel.critical,
    );

    await _plugin.show(
      _N.alarmNotifId,
      '🚨 Ya vas a llegar a: ${stop.name}',
      '${alarm.label} — toca para abrir',
      NotificationDetails(android: androidDetails, iOS: iosDetails),
      payload: '${alarm.id}|${stop.id}',
    );
  }

  Future<void> cancelAlarmNotification() async {
    await _plugin.cancel(_N.alarmNotifId);
  }

  /// Shows a test notification identical to a real alarm notification.
  Future<void> showTestNotification({required String stopName}) async {
    final androidDetails = AndroidNotificationDetails(
      _N.alarmChannelId,
      _N.alarmChannelName,
      channelDescription: 'GeoAlarm arrival alert',
      importance: Importance.max,
      priority: Priority.max,
      fullScreenIntent: true,
      category: AndroidNotificationCategory.alarm,
      visibility: NotificationVisibility.public,
      autoCancel: true,
      ongoing: false,
    );
    const iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentSound: true,
      presentBadge: false,
      interruptionLevel: InterruptionLevel.critical,
    );
    await _plugin.show(
      _N.alarmNotifId,
      '🚨 Ya vas a llegar a: $stopName',
      'Prueba de alarma — toca para abrir',
      NotificationDetails(android: androidDetails, iOS: iosDetails),
      payload: 'test|test',
    );
  }

  Future<void> cancelAll() async {
    await _plugin.cancelAll();
  }
}

// ── Top-level callbacks (required for background response) ───────────────────

void _onNotificationResponse(NotificationResponse response) {
  _handleNotifAction(response);
}

@pragma('vm:entry-point')
void _onBgNotificationResponse(NotificationResponse response) {
  _handleNotifAction(response);
}

void _handleNotifAction(NotificationResponse response) {
  // Tapped the notification body → open ringing screen (handled in app)
  _NotifActionBus.instance._controller.add(
    _NotifPayload(action: _NotifAction.open, payload: response.payload),
  );
}

enum _NotifAction { open }

class _NotifPayload {
  final _NotifAction action;
  final String? payload;
  const _NotifPayload({required this.action, required this.payload});
}

/// Simple bus so other layers can listen to notification taps.
class _NotifActionBus {
  _NotifActionBus._();
  static final _NotifActionBus instance = _NotifActionBus._();

  final _controller = StreamController<_NotifPayload>.broadcast();
  Stream<_NotifPayload> get stream => _controller.stream;
}

/// Public API for listening to notification taps anywhere in the app.
class NotificationActionBus {
  /// Emits the raw payload string when the user taps a notification.
  static Stream<String?> get taps =>
      _NotifActionBus.instance.stream.map((p) => p.payload);
}
