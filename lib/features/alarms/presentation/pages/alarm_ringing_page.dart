import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/providers/app_settings_provider.dart';
import '../../../../core/services/alarm_audio_service.dart';
import '../../../../core/services/notification_service.dart';
import '../../domain/entities/alarm.dart';
import '../../domain/entities/alarm_stop.dart';
import '../providers/alarm_providers.dart';

class AlarmRingingPage extends ConsumerStatefulWidget {
  final String alarmId;
  final String stopId;
  final String stopName;
  final int distanceMeters;

  const AlarmRingingPage({
    super.key,
    required this.alarmId,
    required this.stopId,
    required this.stopName,
    required this.distanceMeters,
  });

  @override
  ConsumerState<AlarmRingingPage> createState() => _AlarmRingingPageState();
}

class _AlarmRingingPageState extends ConsumerState<AlarmRingingPage>
    with TickerProviderStateMixin {
  static const _lockScreenChannel =
      MethodChannel('com.example.geolocation_alarms/lock_screen');

  // Ripple controllers (regular UI)
  late AnimationController _w1, _w2, _w3;

  Timer? _snoozeTimer;
  Timer? _clockTimer;

  int _snoozeSecs = 60;
  DateTime _now = DateTime.now();
  bool _lockScreenEnabled = false;
  LatLng? _currentPos;

  Alarm? _alarm;
  AlarmStop? _stop;

  @override
  void initState() {
    super.initState();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);

    // Ripple waves — each 2 s, staggered by 650 ms
    _w1 = AnimationController(vsync: this, duration: const Duration(seconds: 2))
      ..repeat();
    _w2 = AnimationController(vsync: this, duration: const Duration(seconds: 2));
    _w3 = AnimationController(vsync: this, duration: const Duration(seconds: 2));
    Future.delayed(const Duration(milliseconds: 650), () {
      if (mounted) _w2.repeat();
    });
    Future.delayed(const Duration(milliseconds: 1300), () {
      if (mounted) _w3.repeat();
    });

    WidgetsBinding.instance.addPostFrameCallback((_) => _init());

    // Listen to notification action buttons (Stop / Snooze)
    NotificationActionBus.actions.listen((action) {
      if (action == 'stop') _stopAlarm();
      if (action == 'snooze') _snooze();
    }).onError((_) {});
  }

  void _init() {
    final alarms = ref.read(alarmListProvider).value ?? [];
    _alarm = alarms.cast<Alarm?>().firstWhere(
          (a) => a?.id == widget.alarmId,
          orElse: () => null,
        );
    _stop = _alarm?.stops.cast<AlarmStop?>().firstWhere(
          (s) => s?.id == widget.stopId,
          orElse: () => null,
        );
    _snoozeSecs = _alarm?.settings.snoozeDurationSeconds ?? 60;
    _lockScreenEnabled =
        ref.read(appSettingsProvider).lockScreenEnabled;

    if (_lockScreenEnabled && !kIsWeb) {
      _lockScreenChannel.invokeMethod('enableLockScreen').catchError((_) {});
      _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() => _now = DateTime.now());
      });
    }

    if (mounted) setState(() {});
    _startAlarm();
    _fetchLocation();
  }

  Future<void> _fetchLocation() async {
    if (kIsWeb) return;
    try {
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.high),
      );
      if (mounted) setState(() => _currentPos = LatLng(pos.latitude, pos.longitude));
    } catch (_) {}
  }

  Future<void> _startAlarm() async {
    await AlarmAudioService.instance.play(soundName: _alarm?.settings.sound);
    if (_alarm?.settings.vibration ?? true) {
      await AlarmAudioService.instance.vibrate();
    }
  }

  Future<void> _stopAlarm() async {
    _snoozeTimer?.cancel();
    await AlarmAudioService.instance.stop();
    await NotificationService.instance.cancelAlarmNotification();
    if (!kIsWeb) {
      await _lockScreenChannel
          .invokeMethod('disableLockScreen')
          .catchError((_) {});
    }
    await ref.read(alarmListProvider.notifier).refresh();
    if (mounted) {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
      Navigator.of(context).pop();
    }
  }

  Future<void> _snooze() async {
    await AlarmAudioService.instance.stop();
    await NotificationService.instance.cancelAlarmNotification();
    if (!kIsWeb) {
      await _lockScreenChannel
          .invokeMethod('disableLockScreen')
          .catchError((_) {});
    }
    _snoozeTimer = Timer(Duration(seconds: _snoozeSecs), _startAlarm);
    if (mounted) {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
      Navigator.of(context).pop();
    }
  }

  @override
  void dispose() {
    _w1.dispose();
    _w2.dispose();
    _w3.dispose();
    _snoozeTimer?.cancel();
    _clockTimer?.cancel();
    if (!kIsWeb) {
      _lockScreenChannel
          .invokeMethod('disableLockScreen')
          .catchError((_) {});
    }
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    if (_lockScreenEnabled) return _buildLockScreen();
    return _buildRegular();
  }

  // ── Regular UI ─────────────────────────────────────────────────────────────

  Widget _buildRegular() {
    final stopPos = _stop != null
        ? LatLng(_stop!.lat, _stop!.lng)
        : const LatLng(-2.1894, -79.8891);

    final snoozeLabel = _snoozeSecs >= 60
        ? 'Snooze ${_snoozeSecs ~/ 60} min'
        : 'Snooze ${_snoozeSecs}s';

    return Scaffold(
      body: Stack(
        children: [
          // Background map
          FlutterMap(
            options: MapOptions(
              initialCenter: stopPos,
              initialZoom: 14,
              interactionOptions:
                  const InteractionOptions(flags: InteractiveFlag.none),
            ),
            children: [
              TileLayer(
                urlTemplate:
                    'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.example.geolocation_alarms',
              ),
            ],
          ),

          // Dark gradient overlay
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0xCC000000),
                  Color(0x44000000),
                  Color(0xCC000000),
                ],
                stops: [0.0, 0.45, 1.0],
              ),
            ),
          ),

          // Content
          SafeArea(
            child: Column(
              children: [
                _TopBar(onClose: _stopAlarm),
                const Spacer(flex: 2),
                SizedBox(
                  width: 240,
                  height: 240,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      _RippleRing(controller: _w1),
                      _RippleRing(controller: _w2),
                      _RippleRing(controller: _w3),
                      Container(
                        width: 64,
                        height: 64,
                        decoration: const BoxDecoration(
                          color: AppColors.primary,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.location_pin,
                          color: Colors.white,
                          size: 36,
                        ),
                      ),
                    ],
                  ),
                ),
                const Spacer(flex: 1),
                const Text(
                  "You're almost there!",
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  widget.stopName,
                  style: const TextStyle(
                    fontSize: 16,
                    color: Colors.white70,
                    fontWeight: FontWeight.w500,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 14, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.directions_bus_rounded,
                          color: Colors.white70, size: 16),
                      const SizedBox(width: 6),
                      Text(
                        '${widget.distanceMeters}m away',
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ),
                const Spacer(flex: 2),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 28),
                  child: Column(
                    children: [
                      SizedBox(
                        width: double.infinity,
                        height: 56,
                        child: ElevatedButton.icon(
                          onPressed: _stopAlarm,
                          icon: const Icon(Icons.stop_circle_rounded, size: 20),
                          label: const Text(
                            'Stop Alarm',
                            style: TextStyle(
                                fontSize: 16, fontWeight: FontWeight.w700),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16)),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        height: 48,
                        child: TextButton.icon(
                          onPressed: _snooze,
                          icon: const Icon(Icons.alarm_rounded,
                              size: 18, color: Colors.white70),
                          label: Text(
                            snoozeLabel,
                            style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 15,
                                fontWeight: FontWeight.w500),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── Lock Screen UI ─────────────────────────────────────────────────────────

  Widget _buildLockScreen() {
    final locale = ref.read(appSettingsProvider).locale;
    final isEs = locale.languageCode == 'es';
    final stopPos = _stop != null
        ? LatLng(_stop!.lat, _stop!.lng)
        : const LatLng(-2.1894, -79.8891);

    final snoozeLabel = _snoozeSecs >= 60
        ? (isEs
            ? 'Posponer ${_snoozeSecs ~/ 60} min'
            : 'Snooze ${_snoozeSecs ~/ 60} min')
        : (isEs ? 'Posponer ${_snoozeSecs}s' : 'Snooze ${_snoozeSecs}s');

    final hour = _now.hour.toString().padLeft(2, '0');
    final minute = _now.minute.toString().padLeft(2, '0');

    final weekdays = isEs
        ? ['Lunes', 'Martes', 'Miércoles', 'Jueves', 'Viernes', 'Sábado', 'Domingo']
        : ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
    final months = isEs
        ? ['enero', 'febrero', 'marzo', 'abril', 'mayo', 'junio',
           'julio', 'agosto', 'septiembre', 'octubre', 'noviembre', 'diciembre']
        : ['January', 'February', 'March', 'April', 'May', 'June',
           'July', 'August', 'September', 'October', 'November', 'December'];
    final dayName = weekdays[_now.weekday - 1];
    final monthName = months[_now.month - 1];
    final dateStr = isEs
        ? '$dayName, ${_now.day} de $monthName'
        : '$dayName, $monthName ${_now.day}';

    return Scaffold(
      backgroundColor: Colors.black,
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF0A0A1A), Color(0xFF0D1520), Color(0xFF0A0A1A)],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              const SizedBox(height: 24),

              // ── ARRIVAL DETECTED header ──────────────────────────────────
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _PulsingDot(),
                  const SizedBox(width: 8),
                  Text(
                    isEs ? 'LLEGADA DETECTADA' : 'ARRIVAL DETECTED',
                    style: const TextStyle(
                      color: Color(0xFF00E5FF),
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.5,
                    ),
                  ),
                ],
              ),

              const Spacer(flex: 1),

              // ── Clock ────────────────────────────────────────────────────
              Text(
                '$hour:$minute',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 80,
                  fontWeight: FontWeight.w200,
                  letterSpacing: -2,
                  height: 1.0,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                dateStr,
                style: const TextStyle(
                  color: Colors.white60,
                  fontSize: 15,
                  fontWeight: FontWeight.w400,
                ),
              ),

              const Spacer(flex: 1),

              // ── Mini map card ────────────────────────────────────────────
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 32),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(20),
                  child: SizedBox(
                    height: 160,
                    child: Stack(
                      children: [
                        FlutterMap(
                          options: MapOptions(
                            initialCenter: stopPos,
                            initialZoom: 14,
                            interactionOptions: const InteractionOptions(
                                flags: InteractiveFlag.none),
                          ),
                          children: [
                            TileLayer(
                              urlTemplate:
                                  'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                              userAgentPackageName:
                                  'com.example.geolocation_alarms',
                            ),
                            MarkerLayer(
                              markers: [
                                // Destination pin
                                Marker(
                                  point: stopPos,
                                  width: 32,
                                  height: 32,
                                  child: const Icon(
                                    Icons.location_pin,
                                    color: AppColors.primary,
                                    size: 32,
                                  ),
                                ),
                                // Current location blue dot
                                if (_currentPos != null)
                                  Marker(
                                    point: _currentPos!,
                                    width: 18,
                                    height: 18,
                                    child: Container(
                                      decoration: BoxDecoration(
                                        color: Colors.blue,
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                            color: Colors.white, width: 2.5),
                                        boxShadow: [
                                          BoxShadow(
                                            color: Colors.blue
                                                .withValues(alpha: 0.4),
                                            blurRadius: 6,
                                            spreadRadius: 2,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                        // Dark border overlay
                        Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.1),
                              width: 1,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 16),

              // ── Stop name ────────────────────────────────────────────────
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.location_on_rounded,
                      color: AppColors.primary, size: 16),
                  const SizedBox(width: 6),
                  Text(
                    widget.stopName,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),

              const Spacer(flex: 1),

              // ── Slide to stop ────────────────────────────────────────────
              _SlideToStop(
                onSlideComplete: _stopAlarm,
                isEs: isEs,
              ),

              const SizedBox(height: 20),

              // ── Snooze ───────────────────────────────────────────────────
              TextButton.icon(
                onPressed: _snooze,
                icon: const Icon(Icons.alarm_rounded,
                    size: 16, color: Colors.white54),
                label: Text(
                  snoozeLabel,
                  style: const TextStyle(
                    color: Colors.white54,
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),

              const SizedBox(height: 32),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Pulsing dot ───────────────────────────────────────────────────────────────

class _PulsingDot extends StatefulWidget {
  @override
  State<_PulsingDot> createState() => _PulsingDotState();
}

class _PulsingDotState extends State<_PulsingDot>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (_, child) => Container(
        width: 8,
        height: 8,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Color.lerp(
            const Color(0xFF00E5FF).withValues(alpha: 0.4),
            const Color(0xFF00E5FF),
            _ctrl.value,
          ),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF00E5FF)
                  .withValues(alpha: 0.5 * _ctrl.value),
              blurRadius: 6,
              spreadRadius: 2,
            ),
          ],
        ),
      ),
    );
  }
}

// ── Slide to stop widget ──────────────────────────────────────────────────────

class _SlideToStop extends StatefulWidget {
  final VoidCallback onSlideComplete;
  final bool isEs;

  const _SlideToStop({
    required this.onSlideComplete,
    required this.isEs,
  });

  @override
  State<_SlideToStop> createState() => _SlideToStopState();
}

class _SlideToStopState extends State<_SlideToStop> {
  double _drag = 0;
  static const double _trackW = 300;
  static const double _thumbSz = 56;
  static const double _maxDrag = _trackW - _thumbSz - 8;
  bool _triggered = false;

  @override
  Widget build(BuildContext context) {
    final progress = (_drag / _maxDrag).clamp(0.0, 1.0);

    return SizedBox(
      width: _trackW,
      height: _thumbSz,
      child: Stack(
        alignment: Alignment.centerLeft,
        children: [
          // Track
          Container(
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(28),
              border: Border.all(
                  color: Colors.white.withValues(alpha: 0.2), width: 1),
            ),
          ),
          // Progress fill
          Container(
            width: _thumbSz + 8 + _drag,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(28),
              color: AppColors.primary.withValues(alpha: 0.25 + progress * 0.25),
            ),
          ),
          // Label (fades out as thumb moves right)
          Opacity(
            opacity: (1 - progress * 1.5).clamp(0.0, 1.0),
            child: Align(
              alignment: const Alignment(0.4, 0),
              child: Text(
                widget.isEs ? 'Deslizar para detener' : 'Slide to stop alarm',
                style: const TextStyle(
                  color: Colors.white60,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ),
          // Thumb
          Positioned(
            left: 4 + _drag,
            child: GestureDetector(
              onHorizontalDragUpdate: (d) {
                if (_triggered) return;
                setState(() {
                  _drag = (_drag + d.delta.dx).clamp(0.0, _maxDrag);
                });
                if (_drag >= _maxDrag) {
                  _triggered = true;
                  widget.onSlideComplete();
                }
              },
              onHorizontalDragEnd: (_) {
                if (!_triggered) setState(() => _drag = 0);
              },
              child: Container(
                width: _thumbSz,
                height: _thumbSz,
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.primary.withValues(alpha: 0.5),
                      blurRadius: 16,
                      spreadRadius: 2,
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.chevron_right_rounded,
                  color: Colors.white,
                  size: 28,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Ripple ring widget ────────────────────────────────────────────────────────

class _RippleRing extends AnimatedWidget {
  const _RippleRing({required AnimationController controller})
      : super(listenable: controller);

  @override
  Widget build(BuildContext context) {
    final value = (listenable as Animation<double>).value;
    return Opacity(
      opacity: (1 - value).clamp(0.0, 0.6),
      child: Container(
        width: 240 * value,
        height: 240 * value,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: AppColors.primary.withValues(alpha: 0.25),
          border: Border.all(
              color: AppColors.primary.withValues(alpha: 0.5), width: 1.5),
        ),
      ),
    );
  }
}

// ── Top bar ───────────────────────────────────────────────────────────────────

class _TopBar extends StatelessWidget {
  final VoidCallback onClose;

  const _TopBar({required this.onClose});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.close_rounded, color: Colors.white),
            onPressed: onClose,
          ),
          const Expanded(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.navigation_rounded,
                    color: Color(0xFF00E5FF), size: 14),
                SizedBox(width: 6),
                Text(
                  'ARRIVING NOW',
                  style: TextStyle(
                    color: Color(0xFF00E5FF),
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.2,
                  ),
                ),
              ],
            ),
          ),
          const Icon(Icons.settings_rounded,
              color: Colors.white70, size: 22),
        ],
      ),
    );
  }
}
