import 'package:shared_preferences/shared_preferences.dart';

/// Manages persistent app preferences using SharedPreferences.
class PreferencesService {
  PreferencesService._();
  static final PreferencesService instance = PreferencesService._();

  static const _keyOnboardingSeen = 'onboarding_seen';
  static const _keyPermissionsGranted = 'permissions_granted';

  late SharedPreferences _prefs;

  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
  }

  // ── Onboarding ──────────────────────────────────────────────────────────────

  bool get hasSeenOnboarding => _prefs.getBool(_keyOnboardingSeen) ?? false;

  Future<void> markOnboardingSeen() =>
      _prefs.setBool(_keyOnboardingSeen, true);

  // ── Permissions ─────────────────────────────────────────────────────────────

  /// Returns true if the user previously granted all required permissions
  /// or explicitly chose "Not now" (skipped the permissions screen).
  bool get hasHandledPermissions =>
      _prefs.getBool(_keyPermissionsGranted) ?? false;

  Future<void> markPermissionsHandled() =>
      _prefs.setBool(_keyPermissionsGranted, true);
}
