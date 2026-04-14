import 'package:flutter/material.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/services/preferences_service.dart';
import '../../presentation/widgets/onboarding_slide_widget.dart';
import '../../../permissions/presentation/pages/permissions_page.dart';

class OnboardingPage extends StatefulWidget {
  const OnboardingPage({super.key});

  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends State<OnboardingPage> {
  final PageController _pageController = PageController();
  int _currentPage = 0;

  static final List<OnboardingSlideData> _slides = [
    OnboardingSlideData(
      title: 'Define tu destino',
      description:
          'Busca cualquier lugar en el mapa y establece un radio. GeoAlarm te avisará en el momento en que llegues.',
      icon: Icons.location_on_rounded,
      iconColor: AppColors.primary,
      illustration: _PhoneMockup(
        child: Icon(Icons.map_rounded, size: 64, color: AppColors.primary),
      ),
    ),
    OnboardingSlideData(
      title: 'Funciona con la pantalla apagada',
      description:
          'GeoAlarm monitorea tu ubicación de forma eficiente en segundo plano, ahorrando batería y manteniéndote seguro incluso cuando el teléfono está bloqueado.',
      icon: Icons.lock_outline_rounded,
      iconColor: AppColors.primary,
      illustration: _PhoneMockupWithNotification(),
    ),
    OnboardingSlideData(
      title: 'Despierta al llegar',
      description:
          'No vuelvas a perderte tu parada. GeoAlarm suena fuerte en el momento en que llegas a tu destino, incluso desde el sueño más profundo.',
      icon: Icons.alarm_rounded,
      iconColor: AppColors.primary,
      illustration: _PhoneMockup(
        child: Icon(Icons.alarm_on_rounded, size: 64, color: AppColors.primary),
      ),
    ),
  ];

  void _nextPage() {
    if (_currentPage < _slides.length - 1) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeInOut,
      );
    } else {
      _finish();
    }
  }

  Future<void> _finish() async {
    await PreferencesService.instance.markOnboardingSeen();
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const PermissionsPage()),
    );
  }

  Future<void> _skip() async {
    await PreferencesService.instance.markOnboardingSeen();
    if (!mounted) return;
    // Skip also goes to permissions check
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const PermissionsPage()),
    );
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool isLastPage = _currentPage == _slides.length - 1;

    return Scaffold(
      backgroundColor: AppColors.backgroundLight,
      body: SafeArea(
        child: Column(
          children: [
            // ── Top bar ──────────────────────────────────────────────────────
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              child: Row(
                children: [
                  _DotIndicators(
                    count: _slides.length,
                    current: _currentPage,
                  ),
                  const Spacer(),
                  if (!isLastPage)
                    TextButton(
                      onPressed: _skip,
                      child: Text(
                        'Omitir',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: Colors.grey.shade600,
                        ),
                      ),
                    ),
                ],
              ),
            ),

            // ── Slides ────────────────────────────────────────────────────────
            Expanded(
              child: PageView.builder(
                controller: _pageController,
                onPageChanged: (i) => setState(() => _currentPage = i),
                itemCount: _slides.length,
                itemBuilder: (context, index) =>
                    OnboardingSlideWidget(data: _slides[index]),
              ),
            ),

            // ── Bottom button ─────────────────────────────────────────────────
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 32),
              child: SizedBox(
                width: double.infinity,
                height: 56,
                child: ElevatedButton(
                  onPressed: _nextPage,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        isLastPage ? 'Comenzar' : 'Siguiente',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Icon(
                        isLastPage
                            ? Icons.check_rounded
                            : Icons.arrow_forward_rounded,
                        size: 20,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Dot Indicators ───────────────────────────────────────────────────────────

class _DotIndicators extends StatelessWidget {
  final int count;
  final int current;

  const _DotIndicators({required this.count, required this.current});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: List.generate(count, (i) {
        final bool active = i == current;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          margin: const EdgeInsets.only(right: 6),
          width: active ? 28 : 8,
          height: 8,
          decoration: BoxDecoration(
            color: active ? AppColors.primary : Colors.grey.shade300,
            borderRadius: BorderRadius.circular(4),
          ),
        );
      }),
    );
  }
}

// ── Phone mockup widgets ─────────────────────────────────────────────────────

class _PhoneMockup extends StatelessWidget {
  final Widget child;

  const _PhoneMockup({required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 180,
      height: 300,
      decoration: BoxDecoration(
        color: const Color(0xFF1A1A2E),
        borderRadius: BorderRadius.circular(36),
        border: Border.all(color: const Color(0xFF333355), width: 3),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.2),
            blurRadius: 24,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Center(child: child),
    );
  }
}

class _PhoneMockupWithNotification extends StatelessWidget {
  const _PhoneMockupWithNotification();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 240,
      height: 300,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // Phone body
          Align(
            alignment: Alignment.center,
            child: Container(
              width: 180,
              height: 300,
              decoration: BoxDecoration(
                color: const Color(0xFF1A1A2E),
                borderRadius: BorderRadius.circular(36),
                border:
                    Border.all(color: const Color(0xFF333355), width: 3),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.2),
                    blurRadius: 24,
                    offset: const Offset(0, 12),
                  ),
                ],
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Text(
                    '09:41',
                    style: TextStyle(
                      fontSize: 36,
                      fontWeight: FontWeight.w300,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 16),
                  // Notification card
                  Container(
                    margin: const EdgeInsets.symmetric(horizontal: 12),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFF2D2D44),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            color: AppColors.primary,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Icon(
                            Icons.location_on_rounded,
                            color: Colors.white,
                            size: 18,
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'GEOALARM · NOW',
                                style: TextStyle(
                                  fontSize: 9,
                                  color: Color(0xFF9CA3AF),
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                'Seguimiento activo en segundo plano',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: Colors.white,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          // Floating shield icon (top right)
          Positioned(
            top: 10,
            right: 0,
            child: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.1),
                    blurRadius: 8,
                  ),
                ],
              ),
              child: const Icon(
                Icons.shield_outlined,
                color: AppColors.primary,
                size: 22,
              ),
            ),
          ),
          // Floating leaf icon (left)
          Positioned(
            left: 0,
            bottom: 80,
            child: Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.1),
                    blurRadius: 8,
                  ),
                ],
              ),
              child: const Icon(
                Icons.eco_rounded,
                color: Color(0xFF10B981),
                size: 20,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
