import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_text_styles.dart';
import '../../../../core/services/preferences_service.dart';
import '../widgets/permission_item_widget.dart';
import '../../../home/presentation/pages/home_page.dart';

class PermissionsPage extends StatefulWidget {
  const PermissionsPage({super.key});

  @override
  State<PermissionsPage> createState() => _PermissionsPageState();
}

class _PermissionsPageState extends State<PermissionsPage> {
  bool _isLoading = false;

  Future<void> _requestPermissions() async {
    setState(() => _isLoading = true);

    await [
      Permission.locationWhenInUse,
      Permission.locationAlways,
      Permission.notification,
    ].request();

    await PreferencesService.instance.markPermissionsHandled();
    _navigateToHome();
  }

  Future<void> _skipPermissions() async {
    await PreferencesService.instance.markPermissionsHandled();
    _navigateToHome();
  }

  void _navigateToHome() {
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const HomePage()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.backgroundLight,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const Spacer(flex: 2),

              // ── Illustration ──────────────────────────────────────────────
              Container(
                width: 180,
                height: 180,
                decoration: BoxDecoration(
                  color: AppColors.primaryLight,
                  borderRadius: BorderRadius.circular(32),
                ),
                child: const Icon(
                  Icons.location_on_rounded,
                  size: 80,
                  color: AppColors.primary,
                ),
              ),

              const Spacer(flex: 2),

              // ── Title & subtitle ──────────────────────────────────────────
              Text(
                'Power up your GeoAlarm',
                style: AppTextStyles.permissionTitle,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              Text(
                'To ensure GeoAlarm wakes you up exactly when you arrive, we need access to a few things:',
                style: AppTextStyles.permissionSubtitle,
                textAlign: TextAlign.center,
              ),

              const SizedBox(height: 32),

              // ── Permission items ──────────────────────────────────────────
              const PermissionItemWidget(
                icon: Icons.location_on_rounded,
                iconColor: AppColors.primary,
                iconBg: AppColors.primaryLight,
                title: 'Location Access',
                description:
                    'Required to track your journey and detect when you reach your destination.',
              ),
              const SizedBox(height: 12),
              const PermissionItemWidget(
                icon: Icons.notifications_rounded,
                iconColor: Color(0xFF7C3AED),
                iconBg: Color(0xFFF3E8FF),
                title: 'Notifications',
                description:
                    'Ensures the alarm rings loudly even if the app is running in the background.',
              ),

              const Spacer(flex: 3),

              // ── Allow Access button ───────────────────────────────────────
              SizedBox(
                width: double.infinity,
                height: 56,
                child: ElevatedButton(
                  onPressed: _isLoading ? null : _requestPermissions,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: _isLoading
                      ? const SizedBox(
                          width: 24,
                          height: 24,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.5,
                            valueColor:
                                AlwaysStoppedAnimation<Color>(Colors.white),
                          ),
                        )
                      : const Text(
                          'Allow Access',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                ),
              ),

              const SizedBox(height: 16),

              // ── Not now button ────────────────────────────────────────────
              TextButton(
                onPressed: _isLoading ? null : _skipPermissions,
                child: Text(
                  'Not now',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                    color: Colors.grey.shade600,
                  ),
                ),
              ),

              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}
