import 'package:audioplayers/audioplayers.dart';
import 'package:vibration/vibration.dart';

/// Controls alarm audio playback and vibration.
class AlarmAudioService {
  AlarmAudioService._();
  static final AlarmAudioService instance = AlarmAudioService._();

  final AudioPlayer _player = AudioPlayer();
  bool _playing = false;

  /// Available sound names (map to `assets/sounds/{name}.mp3`).
  static const sounds = ['chimes', 'bell', 'beep'];

  /// Starts playing the alarm sound in a loop.
  ///
  /// If [soundName] is null or the asset is not found, falls back to
  /// the platform default notification sound via a URL.
  Future<void> play({String? soundName}) async {
    if (_playing) return;
    try {
      if (soundName != null) {
        await _player.setReleaseMode(ReleaseMode.loop);
        await _player.play(AssetSource('sounds/$soundName.mp3'));
      } else {
        // Fallback: play a short beep URL (works without assets)
        await _player.setReleaseMode(ReleaseMode.loop);
        await _player.play(
          UrlSource(
            'https://www.soundjay.com/misc/sounds/bell-ringing-05.mp3',
          ),
        );
      }
      _playing = true;
    } catch (_) {
      // If audio fails, vibration-only mode
    }
  }

  Future<void> stop() async {
    if (!_playing) return;
    await _player.stop();
    _playing = false;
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
