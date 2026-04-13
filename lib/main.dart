import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'app/app.dart';
import 'core/services/background_alarm_service.dart';
import 'core/services/notification_service.dart';
import 'core/services/preferences_service.dart';
import 'features/alarms/data/models/alarm_hive_model.dart';
import 'features/alarms/data/models/alarm_settings_hive_model.dart';
import 'features/alarms/data/models/alarm_stop_hive_model.dart';
import 'features/alarms/data/repositories/alarm_repository_impl.dart';
import 'features/home/presentation/pages/home_page.dart';
import 'features/onboarding/presentation/pages/onboarding_page.dart';
import 'features/permissions/presentation/pages/permissions_page.dart';

/// Routing logic:
///  1. First time ever → Onboarding → Permissions → Home
///  2. Seen onboarding, permissions not yet handled → Permissions → Home
///  3. Everything done → Home directly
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
  if (!kIsWeb) {
    await NotificationService.instance.init();
    await BackgroundAlarmService.instance.configure();
  }

  runApp(GeoAlarmApp(initialPage: _resolveInitialPage()));
}

Widget _resolveInitialPage() {
  final prefs = PreferencesService.instance;
  if (!prefs.hasSeenOnboarding) return const OnboardingPage();
  if (!prefs.hasHandledPermissions) return const PermissionsPage();
  return const HomePage();
}
