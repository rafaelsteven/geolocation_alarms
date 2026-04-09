import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/services/alarm_audio_service.dart';
import '../../../../core/services/notification_service.dart';
import '../providers/alarm_providers.dart';

/// Full-screen alarm ringing page.
/// Launched when the background service fires 'alarm_triggered'.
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
    with SingleTickerProviderStateMixin {
  late AnimationController _pulseCtrl;
  late Animation<double> _pulseAnim;
  Timer? _snoozeTimer;

  @override
  void initState() {
    super.initState();

    // Keep screen on
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);

    // Pulse animation
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    )..repeat(reverse: true);
    _pulseAnim = Tween<double>(begin: 0.95, end: 1.05).animate(
      CurvedAnimation(parent: _pulseCtrl, curve: Curves.easeInOut),
    );

    // Audio + vibration
    _startAlarm();

    // Listen to notification actions (Stop / Snooze from notification)
    NotificationActionBus.actions.listen((action) {
      if (action == 'stop') _stopAlarm();
      if (action == 'snooze') _snooze();
    });
  }

  Future<void> _startAlarm() async {
    final alarms = ref.read(alarmListProvider).value ?? [];
    final alarm = alarms.cast().firstWhere(
          (a) => a.id == widget.alarmId,
          orElse: () => null,
        );
    final settings = alarm?.settings;

    await AlarmAudioService.instance.play(soundName: settings?.sound);
    if (settings?.vibration ?? true) {
      await AlarmAudioService.instance.vibrate();
    }
  }

  void _stopAlarm() async {
    _snoozeTimer?.cancel();
    await AlarmAudioService.instance.stop();
    await NotificationService.instance.cancelAlarmNotification();

    // Mark stop triggered via provider (if not already done by bg service)
    await ref.read(alarmListProvider.notifier).refresh();

    if (mounted) {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
      Navigator.of(context).pop();
    }
  }

  void _snooze() async {
    await AlarmAudioService.instance.stop();
    await NotificationService.instance.cancelAlarmNotification();

    setState(() {});

    // Tell background service to snooze this stop
    // (simple timer on UI side; bg service also gets snooze via invoke)
    _snoozeTimer = Timer(const Duration(minutes: 2), _startAlarm);

    if (mounted) {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
      Navigator.of(context).pop();
    }
  }

  @override
  void dispose() {
    _pulseCtrl.dispose();
    _snoozeTimer?.cancel();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.backgroundDark,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Column(
            children: [
              const Spacer(flex: 2),

              // ── Pulsing icon ────────────────────────────────────────────
              ScaleTransition(
                scale: _pulseAnim,
                child: Container(
                  width: 140,
                  height: 140,
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.15),
                    shape: BoxShape.circle,
                    border: Border.all(
                        color: AppColors.primary.withValues(alpha: 0.4),
                        width: 2),
                  ),
                  child: const Icon(
                    Icons.location_on_rounded,
                    color: AppColors.primary,
                    size: 72,
                  ),
                ),
              ),

              const Spacer(flex: 1),

              // ── Main text ───────────────────────────────────────────────
              const Text(
                '¡Ya vas a llegar!',
                style: TextStyle(
                  fontSize: 16,
                  color: AppColors.textMuted,
                  fontWeight: FontWeight.w500,
                  letterSpacing: 1,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                widget.stopName,
                style: const TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.w900,
                  color: AppColors.textLight,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              Text(
                '${widget.distanceMeters}m away',
                style: const TextStyle(
                  fontSize: 18,
                  color: AppColors.primary,
                  fontWeight: FontWeight.w600,
                ),
              ),

              const Spacer(flex: 2),

              // ── Buttons ─────────────────────────────────────────────────
              SizedBox(
                width: double.infinity,
                height: 60,
                child: ElevatedButton(
                  onPressed: _stopAlarm,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.error,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18)),
                  ),
                  child: const Text(
                    'Stop Alarm',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                  ),
                ),
              ),

              const SizedBox(height: 16),

              SizedBox(
                width: double.infinity,
                height: 52,
                child: OutlinedButton(
                  onPressed: _snooze,
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(
                        color: AppColors.textMuted, width: 1.5),
                    foregroundColor: AppColors.textMuted,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18)),
                  ),
                  child: const Text(
                    'Snooze 2 min',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                  ),
                ),
              ),

              const Spacer(flex: 1),
            ],
          ),
        ),
      ),
    );
  }
}
