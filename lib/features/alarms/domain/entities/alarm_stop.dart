/// A single geo-point (stop) that is part of an [Alarm].
class AlarmStop {
  final String id;

  /// Human-readable name / address.
  final String name;

  final double lat;
  final double lng;

  /// Overrides the alarm's default radius. Null = use default.
  final double? radiusMeters;

  /// Whether this stop has already fired (in one-time or repeat mode).
  final bool isTriggered;

  const AlarmStop({
    required this.id,
    required this.name,
    required this.lat,
    required this.lng,
    this.radiusMeters,
    this.isTriggered = false,
  });

  AlarmStop copyWith({
    String? id,
    String? name,
    double? lat,
    double? lng,
    double? radiusMeters,
    bool? isTriggered,
    bool clearRadius = false,
  }) {
    return AlarmStop(
      id: id ?? this.id,
      name: name ?? this.name,
      lat: lat ?? this.lat,
      lng: lng ?? this.lng,
      radiusMeters: clearRadius ? null : (radiusMeters ?? this.radiusMeters),
      isTriggered: isTriggered ?? this.isTriggered,
    );
  }

  @override
  String toString() => 'AlarmStop($name [$lat,$lng] r=${radiusMeters}m triggered=$isTriggered)';
}
