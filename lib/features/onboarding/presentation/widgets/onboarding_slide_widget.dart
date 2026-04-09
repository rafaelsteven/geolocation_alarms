import 'package:flutter/material.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_text_styles.dart';

class OnboardingSlideData {
  final String title;
  final String description;
  final IconData icon;
  final Color iconColor;
  final Widget? illustration;

  const OnboardingSlideData({
    required this.title,
    required this.description,
    required this.icon,
    this.iconColor = AppColors.primary,
    this.illustration,
  });
}

class OnboardingSlideWidget extends StatelessWidget {
  final OnboardingSlideData data;

  const OnboardingSlideWidget({super.key, required this.data});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Spacer(flex: 2),
          _Illustration(data: data),
          const Spacer(flex: 2),
          Text(
            data.title,
            style: AppTextStyles.onboardingTitle,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          Text(
            data.description,
            style: AppTextStyles.onboardingBody,
            textAlign: TextAlign.center,
          ),
          const Spacer(flex: 3),
        ],
      ),
    );
  }
}

class _Illustration extends StatelessWidget {
  final OnboardingSlideData data;

  const _Illustration({required this.data});

  @override
  Widget build(BuildContext context) {
    if (data.illustration != null) return data.illustration!;

    return Container(
      width: 200,
      height: 200,
      decoration: BoxDecoration(
        color: AppColors.primaryLight,
        borderRadius: BorderRadius.circular(32),
      ),
      child: Icon(data.icon, size: 96, color: data.iconColor),
    );
  }
}
