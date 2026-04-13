import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../services/preferences_service.dart';

/// In-memory snapshot of all user-facing app settings.
class AppSettings {
  final ThemeMode themeMode;
  final Locale locale;
  final String? defaultSound;
  final bool vibration;
  final bool highVolume;
  final bool lockScreenEnabled;

  const AppSettings({
    this.themeMode = ThemeMode.system,
    this.locale = const Locale('en'),
    this.defaultSound,
    this.vibration = true,
    this.highVolume = false,
    this.lockScreenEnabled = false,
  });

  AppSettings copyWith({
    ThemeMode? themeMode,
    Locale? locale,
    String? defaultSound,
    bool? vibration,
    bool? highVolume,
    bool? lockScreenEnabled,
    bool clearSound = false,
  }) =>
      AppSettings(
        themeMode: themeMode ?? this.themeMode,
        locale: locale ?? this.locale,
        defaultSound:
            clearSound ? null : (defaultSound ?? this.defaultSound),
        vibration: vibration ?? this.vibration,
        highVolume: highVolume ?? this.highVolume,
        lockScreenEnabled: lockScreenEnabled ?? this.lockScreenEnabled,
      );
}

class AppSettingsNotifier extends StateNotifier<AppSettings> {
  AppSettingsNotifier()
      : super(_fromPrefs(PreferencesService.instance));

  static AppSettings _fromPrefs(PreferencesService p) => AppSettings(
        themeMode: p.themeMode,
        locale: p.locale,
        defaultSound: p.defaultSound,
        vibration: p.vibration,
        highVolume: p.highVolume,
        lockScreenEnabled: p.lockScreenEnabled,
      );

  final _prefs = PreferencesService.instance;

  Future<void> setThemeMode(ThemeMode mode) async {
    await _prefs.setThemeMode(mode);
    state = state.copyWith(themeMode: mode);
  }

  Future<void> setLocale(Locale locale) async {
    await _prefs.setLocale(locale);
    state = state.copyWith(locale: locale);
  }

  Future<void> setDefaultSound(String? sound) async {
    await _prefs.setDefaultSound(sound);
    state = state.copyWith(
        defaultSound: sound, clearSound: sound == null);
  }

  Future<void> setVibration(bool value) async {
    await _prefs.setVibration(value);
    state = state.copyWith(vibration: value);
  }

  Future<void> setHighVolume(bool value) async {
    await _prefs.setHighVolume(value);
    state = state.copyWith(highVolume: value);
  }

  Future<void> setLockScreenEnabled(bool value) async {
    await _prefs.setLockScreenEnabled(value);
    state = state.copyWith(lockScreenEnabled: value);
  }
}

final appSettingsProvider =
    StateNotifierProvider<AppSettingsNotifier, AppSettings>(
  (ref) => AppSettingsNotifier(),
);
