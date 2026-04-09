import 'package:flutter/material.dart';
import '../../../../core/constants/app_colors.dart';

class RadiusSliderWidget extends StatelessWidget {
  final double value;
  final ValueChanged<double> onChanged;
  final double min;
  final double max;

  const RadiusSliderWidget({
    super.key,
    required this.value,
    required this.onChanged,
    this.min = 100,
    this.max = 5000,
  });

  String _label(double v) {
    if (v >= 1000) return '${(v / 1000).toStringAsFixed(1)}km';
    return '${v.toInt()}m';
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Trigger Zone',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
            ),
            Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.primaryLight,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                _label(value),
                style: const TextStyle(
                  color: AppColors.primary,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
            ),
          ],
        ),
        SliderTheme(
          data: SliderThemeData(
            activeTrackColor: AppColors.primary,
            inactiveTrackColor: Colors.grey.shade200,
            thumbColor: Colors.white,
            thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 12),
            overlayColor: AppColors.primary.withValues(alpha: 0.1),
            trackHeight: 4,
          ),
          child: Slider(
            value: value.clamp(min, max),
            min: min,
            max: max,
            divisions: ((max - min) / 100).toInt(),
            onChanged: onChanged,
          ),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(_label(min),
                style: const TextStyle(
                    fontSize: 11, color: AppColors.textSecondary)),
            Text('1km',
                style: const TextStyle(
                    fontSize: 11, color: AppColors.textSecondary)),
            Text(_label(max),
                style: const TextStyle(
                    fontSize: 11, color: AppColors.textSecondary)),
          ],
        ),
      ],
    );
  }
}
