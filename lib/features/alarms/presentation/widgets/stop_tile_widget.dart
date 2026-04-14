import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/app_colors.dart';
import '../../domain/entities/alarm_stop.dart';
import '../providers/edit_alarm_provider.dart';

/// Reorderable list of stops shown inside the Edit Alarm page.
class StopTileWidget extends ConsumerWidget {
  final AlarmStop stop;
  final int index;
  final bool showRadiusField;

  const StopTileWidget({
    super.key,
    required this.stop,
    required this.index,
    required this.showRadiusField,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 0, vertical: 2),
      leading: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: stop.isTriggered
              ? AppColors.success.withValues(alpha: 0.15)
              : AppColors.primaryLight,
          shape: BoxShape.circle,
        ),
        child: Icon(
          stop.isTriggered
              ? Icons.check_circle_rounded
              : Icons.location_on_rounded,
          color: stop.isTriggered ? AppColors.success : AppColors.primary,
          size: 18,
        ),
      ),
      title: Text(
        stop.name,
        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Text(
        '${stop.lat.toStringAsFixed(5)}, ${stop.lng.toStringAsFixed(5)}'
        '${!showRadiusField && stop.radiusMeters != null ? ' · ${stop.radiusMeters!.toInt()}m' : ''}',
        style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Per-stop radius field (when sameRadius is off)
          if (showRadiusField)
            SizedBox(
              width: 56,
              child: TextFormField(
                initialValue: stop.radiusMeters?.toInt().toString() ?? '',
                keyboardType: TextInputType.number,
                textAlign: TextAlign.center,
                decoration: InputDecoration(
                  isDense: true,
                  hintText: 'r(m)',
                  hintStyle:
                      const TextStyle(fontSize: 11, color: AppColors.textMuted),
                  contentPadding: const EdgeInsets.symmetric(
                      vertical: 6, horizontal: 6),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                onChanged: (v) {
                  final r = double.tryParse(v);
                  if (r != null) {
                    ref.read(editAlarmProvider.notifier).updateStop(
                          stop.copyWith(radiusMeters: r),
                        );
                  }
                },
              ),
            ),
          const SizedBox(width: 4),
          IconButton(
            icon: const Icon(Icons.delete_outline_rounded,
                color: AppColors.error, size: 20),
            onPressed: () {
              ref.read(editAlarmProvider.notifier).removeStop(stop.id);
            },
            tooltip: 'Remove stop',
          ),
          ReorderableDragStartListener(
            index: index,
            child: const Icon(Icons.drag_handle_rounded,
                color: AppColors.textMuted),
          ),
        ],
      ),
    );
  }
}
