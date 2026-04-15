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
  /// Uses the Android ALARM audio stream so it overrides silent/vibrate mode.
  /// [soundName] can be:
  ///   - null / 'alarm' / 'ringtone' / 'notification' → system sound URI
  ///   - A file path starting with '/' → custom file on device
  Future<void> play({String? soundName}) async {
    if (_playing) return;
    try {
      // Set audio context to alarm stream BEFORE playing.
      // This ensures sound plays even when the phone is on silent/vibrate.
      await _player.setAudioContext(AudioContext(
        android: AudioContextAndroid(
          contentType: AndroidContentType.sonification,
          usageType: AndroidUsageType.alarm,
          audioFocus: AndroidAudioFocus.gainTransientExclusive,
          isSpeakerphoneOn: false,
          stayAwake: true,
        ),
        iOS: AudioContextIOS(
          category: AVAudioSessionCategory.playback,
          options: const {},
        ),
      ));

      await _player.setReleaseMode(ReleaseMode.loop);

      if (isCustomPath(soundName) && File(soundName!).existsSync()) {
        await _player.play(DeviceFileSource(soundName));
      } else {
        await _player.play(UrlSource(systemUri(soundName)));
      }
      _playing = true;
    } catch (_) {
      // Audio failed — continue in vibration-only mode.
      _playing = false;
    }
  }

  Future<void> stop() async {
    _playing = false;
    try {
      await _player.stop();
    } catch (_) {}
    try {
      await Vibration.cancel();
    } catch (_) {}
  }

  /// Starts looping vibration. Returns immediately (fire-and-forget on device).
  Future<void> vibrate() async {
    try {
      final canVibrate = await Vibration.hasVibrator();
      if (canVibrate != true) return;
      // repeat: 0 loops the pattern from index 0 indefinitely.
      // This call returns as soon as the native command is sent.
      await Vibration.vibrate(
        pattern: [0, 500, 300, 500, 300, 1000],
        repeat: 0,
      );
    } catch (_) {}
  }

  bool get isPlaying => _playing;
}
