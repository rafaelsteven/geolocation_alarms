import 'dart:ui' show PlatformDispatcher;
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Manages persistent app preferences using SharedPreferences.
class PreferencesService {
  PreferencesService._();
  static final PreferencesService instance = PreferencesService._();

  static const _keyOnboardingSeen = 'onboarding_seen';
  static const _keyPermissionsGranted = 'permissions_granted';

  // ── App Settings ─────────────────────────────────────────────────────────
  static const _kTheme = 'settings_theme';
  static const _kLocale = 'settings_locale';
  static const _kSound = 'settings_sound';
  static const _kVibration = 'settings_vibration';
  static const _kHighVolume = 'settings_high_volume';
  static const _kLockScreen = 'settings_lock_screen';

  late SharedPreferences _prefs;

  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
  }

  // ── Onboarding ──────────────────────────────────────────────────────────────

  bool get hasSeenOnboarding => _prefs.getBool(_keyOnboardingSeen) ?? false;

  Future<void> markOnboardingSeen() =>
      _prefs.setBool(_keyOnboardingSeen, true);

  // ── Permissions ─────────────────────────────────────────────────────────────

  bool get hasHandledPermissions =>
      _prefs.getBool(_keyPermissionsGranted) ?? false;

  Future<void> markPermissionsHandled() =>
      _prefs.setBool(_keyPermissionsGranted, true);

  // ── Theme ────────────────────────────────────────────────────────────────────

  ThemeMode get themeMode {
    switch (_prefs.getString(_kTheme)) {
      case 'light':
        return ThemeMode.light;
      case 'dark':
        return ThemeMode.dark;
      default:
        return ThemeMode.system;
    }
  }

  Future<void> setThemeMode(ThemeMode mode) {
    final value = mode == ThemeMode.light
        ? 'light'
        : mode == ThemeMode.dark
            ? 'dark'
            : 'system';
    return _prefs.setString(_kTheme, value);
  }

  // ── Locale ───────────────────────────────────────────────────────────────────

  Locale get locale {
    final saved = _prefs.getString(_kLocale);
    if (saved != null) return Locale(saved);
    // Default to device language (es if Spanish, otherwise en)
    final deviceLang = PlatformDispatcher.instance.locale.languageCode;
    return deviceLang == 'es' ? const Locale('es') : const Locale('en');
  }

  Future<void> setLocale(Locale locale) =>
      _prefs.setString(_kLocale, locale.languageCode);

  // ── Sound ────────────────────────────────────────────────────────────────────

  String? get defaultSound => _prefs.getString(_kSound);

  Future<void> setDefaultSound(String? sound) {
    if (sound == null) return _prefs.remove(_kSound);
    return _prefs.setString(_kSound, sound);
  }

  // ── Vibration ────────────────────────────────────────────────────────────────

  bool get vibration => _prefs.getBool(_kVibration) ?? true;

  Future<void> setVibration(bool value) =>
      _prefs.setBool(_kVibration, value);

  // ── High Volume ──────────────────────────────────────────────────────────────

  bool get highVolume => _prefs.getBool(_kHighVolume) ?? false;

  Future<void> setHighVolume(bool value) =>
      _prefs.setBool(_kHighVolume, value);

  // ── Lock Screen ──────────────────────────────────────────────────────────────

  bool get lockScreenEnabled => _prefs.getBool(_kLockScreen) ?? false;

  Future<void> setLockScreenEnabled(bool value) =>
      _prefs.setBool(_kLockScreen, value);
}
