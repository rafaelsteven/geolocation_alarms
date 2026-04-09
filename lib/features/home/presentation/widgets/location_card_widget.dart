import 'package:flutter/material.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_text_styles.dart';

class LocationCardWidget extends StatelessWidget {
  final String locationName;
  final String accuracy;
  final bool gpsActive;

  const LocationCardWidget({
    super.key,
    required this.locationName,
    required this.accuracy,
    required this.gpsActive,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.cardDark,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.my_location_rounded,
                size: 14,
                color: AppColors.primary,
              ),
              const SizedBox(width: 6),
              Text(
                'CURRENT LOCATION',
                style: AppTextStyles.sectionLabel,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(locationName, style: AppTextStyles.locationName),
          const SizedBox(height: 6),
          Row(
            children: [
              Text(
                'Accuracy: $accuracy',
                style: AppTextStyles.locationDetail,
              ),
              Text(
                ' • ',
                style: AppTextStyles.locationDetail,
              ),
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  color: gpsActive ? AppColors.success : AppColors.error,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 4),
              Text(
                gpsActive ? 'GPS Active' : 'GPS Off',
                style: AppTextStyles.locationDetail.copyWith(
                  color: gpsActive ? AppColors.success : AppColors.error,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
