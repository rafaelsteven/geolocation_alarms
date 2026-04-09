/// Configuration for an [Alarm]: trigger sensitivity, audio, vibration, etc.
class AlarmSettings {
  /// Default geofence radius in metres (used when stop has no custom radius).
  final double defaultRadiusMeters;

  /// When true all stops share [defaultRadiusMeters]; when false each stop
  /// can have its own radius.
  final bool sameRadiusForAll;

  /// Sound asset name (without extension). E.g. "chimes".
  /// Null = default notification sound.
  final String? sound;

  /// Whether to vibrate when the alarm fires.
  final bool vibration;

  /// One-time: alarm deactivates after all stops fire once.
  /// Repeat: keeps monitoring until manually disabled.
  final bool isOneTime;

  /// How many consecutive location readings inside the radius are required
  /// before the alarm fires (anti-false-positive).
  final int triggerConsecutiveReadings;

  /// Interval between location polls in seconds (background service).
  final int locationIntervalSeconds;

  /// Snooze duration in seconds (default 120 = 2 minutes).
  final int snoozeDurationSeconds;

  const AlarmSettings({
    this.defaultRadiusMeters = 500,
    this.sameRadiusForAll = true,
    this.sound,
    this.vibration = true,
    this.isOneTime = true,
    this.triggerConsecutiveReadings = 2,
    this.locationIntervalSeconds = 15,
    this.snoozeDurationSeconds = 120,
  });

  AlarmSettings copyWith({
    double? defaultRadiusMeters,
    bool? sameRadiusForAll,
    String? sound,
    bool? vibration,
    bool? isOneTime,
    int? triggerConsecutiveReadings,
    int? locationIntervalSeconds,
    int? snoozeDurationSeconds,
    bool clearSound = false,
  }) {
    return AlarmSettings(
      defaultRadiusMeters: defaultRadiusMeters ?? this.defaultRadiusMeters,
      sameRadiusForAll: sameRadiusForAll ?? this.sameRadiusForAll,
      sound: clearSound ? null : (sound ?? this.sound),
      vibration: vibration ?? this.vibration,
      isOneTime: isOneTime ?? this.isOneTime,
      triggerConsecutiveReadings:
          triggerConsecutiveReadings ?? this.triggerConsecutiveReadings,
      locationIntervalSeconds:
          locationIntervalSeconds ?? this.locationIntervalSeconds,
      snoozeDurationSeconds:
          snoozeDurationSeconds ?? this.snoozeDurationSeconds,
    );
  }
}
