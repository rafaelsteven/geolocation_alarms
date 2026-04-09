import 'package:flutter/material.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_text_styles.dart';
import '../../data/models/alarm_model.dart';

class AlarmTileWidget extends StatelessWidget {
  final AlarmModel alarm;
  final ValueChanged<bool> onToggle;
  final VoidCallback? onTap;

  const AlarmTileWidget({
    super.key,
    required this.alarm,
    required this.onToggle,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: AppColors.cardDarkSecondary,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            // ── Icon ─────────────────────────────────────────────────────────
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: alarm.isActive ? alarm.iconBg : AppColors.iconGreyBg,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                alarm.icon,
                color: alarm.isActive ? alarm.iconColor : AppColors.textMuted,
                size: 22,
              ),
            ),
            const SizedBox(width: 14),

            // ── Info ──────────────────────────────────────────────────────────
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    alarm.name,
                    style: AppTextStyles.alarmName.copyWith(
                      color: alarm.isActive
                          ? AppColors.textLight
                          : AppColors.textMuted,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    'Radius: ${alarm.radiusLabel} • ${alarm.triggerLabel}',
                    style: AppTextStyles.alarmSubtitle,
                  ),
                ],
              ),
            ),

            // ── Toggle ────────────────────────────────────────────────────────
            Switch(
              value: alarm.isActive,
              onChanged: onToggle,
              activeThumbColor: Colors.white,
              activeTrackColor: AppColors.primary,
              inactiveThumbColor: Colors.white,
              inactiveTrackColor: AppColors.alarmInactive,
              trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
            ),
          ],
        ),
      ),
    );
  }
}
