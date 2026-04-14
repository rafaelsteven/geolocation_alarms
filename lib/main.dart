import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'app/app.dart';
import 'core/services/background_alarm_service.dart';
import 'core/services/notification_service.dart';
import 'core/services/preferences_service.dart';
import 'core/services/tile_cache_service.dart';
import 'features/alarms/data/models/alarm_hive_model.dart';
import 'features/alarms/data/models/alarm_settings_hive_model.dart';
import 'features/alarms/data/models/alarm_stop_hive_model.dart';
import 'features/alarms/data/repositories/alarm_repository_impl.dart';
import 'features/alarms/presentation/pages/alarm_ringing_page.dart';
import 'features/home/presentation/pages/home_page.dart';
import 'features/onboarding/presentation/pages/onboarding_page.dart';
import 'features/permissions/presentation/pages/permissions_page.dart';

/// Routing logic:
///  1. First time ever → Onboarding → Permissions → Home
///  2. Seen onboarding, permissions not yet handled → Permissions → Home
///  3. App launched by tapping an alarm notification → AlarmRingingPage (then Home)
///  4. Everything done → Home directly
void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // ── Hive setup ──────────────────────────────────────────────────
  await Hive.initFlutter();
  Hive.registerAdapter(AlarmSettingsHiveAdapter());
  Hive.registerAdapter(AlarmStopHiveAdapter());
  Hive.registerAdapter(AlarmHiveAdapter());
  await AlarmRepositoryImpl.openBox();

  // ── Other services ──────────────────────────────────────────────
  await PreferencesService.instance.init();
  await TileCacheService.instance.init();

  Widget? notifPage;
  if (!kIsWeb) {
    await NotificationService.instance.init();
    await BackgroundAlarmService.instance.configure();

    // If the app was opened by tapping an alarm notification,
    // navigate directly to the ringing page.
    final launchDetails =
        await NotificationService.instance.getLaunchDetails();
    if (launchDetails != null &&
        launchDetails.didNotificationLaunchApp &&
        launchDetails.notificationResponse?.payload != null) {
      notifPage = _ringingPageFromPayload(
          launchDetails.notificationResponse!.payload!);
    }
  }

  runApp(GeoAlarmApp(
    initialPage: notifPage ?? _resolveInitialPage(),
  ));
}

Widget _resolveInitialPage() {
  final prefs = PreferencesService.instance;
  if (!prefs.hasSeenOnboarding) return const OnboardingPage();
  if (!prefs.hasHandledPermissions) return const PermissionsPage();
  return const HomePage();
}

/// Parses an alarm notification payload (`alarmId|stopId`) and returns
/// an [AlarmRingingPage] if the referenced alarm/stop exists.
Widget? _ringingPageFromPayload(String payload) {
  final parts = payload.split('|');
  if (parts.length < 2) return null;
  final alarmId = parts[0];
  final stopId = parts[1];

  try {
    final repo = AlarmRepositoryImpl();
    // Synchronous read from the already-open Hive box
    final alarms = repo.getAllSync();
    final alarm = alarms.cast<dynamic>().firstWhere(
          (a) => a.id == alarmId,
          orElse: () => null,
        );
    if (alarm == null) return null;
    final stop = alarm.stops.cast<dynamic>().firstWhere(
          (s) => s.id == stopId,
          orElse: () => null,
        );
    if (stop == null) return null;

    return AlarmRingingPage(
      alarmId: alarmId,
      stopId: stopId,
      stopName: stop.name as String,
      distanceMeters: 0,
    );
  } catch (_) {
    return null;
  }
}
