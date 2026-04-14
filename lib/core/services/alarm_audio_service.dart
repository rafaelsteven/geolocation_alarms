import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:vibration/vibration.dart';

/// Controls alarm audio playback and vibration.
class AlarmAudioService {
  AlarmAudioService._();
  static final AlarmAudioService instance = AlarmAudioService._();

  final AudioPlayer _player = AudioPlayer();
  bool _playing = false;

  /// Built-in sound keys. Each maps to an Android system content URI.
  static const sounds = ['alarm', 'ringtone', 'notification'];

  /// Human-readable labels for each built-in sound.
  static const soundLabels = [
    'Alarma del sistema',
    'Tono de llamada',
    'Notificación',
  ];

  /// Returns the Android content:// URI for a built-in sound key.
  static String systemUri(String? key) {
    switch (key) {
      case 'ringtone':
        return 'content://settings/System/ringtone';
      case 'notification':
        return 'content://settings/System/notification_sound';
      default:
        // 'alarm' and null both use the system alarm sound
        return 'content://settings/System/alarm_alert';
    }
  }

  /// Returns true if [soundName] is a file-system path (custom sound).
  static bool isCustomPath(String? soundName) =>
      soundName != null && soundName.startsWith('/');

  /// Starts playing the alarm sound in a loop.
  ///
  /// [soundName] can be:
  ///   - null / 'alarm' / 'ringtone' / 'notification' → system sound URI
  ///   - A file path starting with '/' → custom file on device
  Future<void> play({String? soundName}) async {
    if (_playing) return;
    try {
      await _player.setReleaseMode(ReleaseMode.loop);

      if (isCustomPath(soundName) && File(soundName!).existsSync()) {
        await _player.play(DeviceFileSource(soundName));
      } else {
        // UrlSource on Android handles content:// URIs via ExoPlayer
        await _player.play(UrlSource(systemUri(soundName)));
      }
      _playing = true;
    } catch (_) {
      // If audio fails, continue in vibration-only mode
      _playing = false;
    }
  }

  Future<void> stop() async {
    _playing = false;
    try {
      await _player.stop();
    } catch (_) {}
    await Vibration.cancel();
  }

  Future<void> vibrate() async {
    final canVibrate = await Vibration.hasVibrator();
    if (!canVibrate) return;
    await Vibration.vibrate(
      pattern: [0, 500, 300, 500, 300, 1000],
      repeat: 0,
    );
  }

  bool get isPlaying => _playing;
}
