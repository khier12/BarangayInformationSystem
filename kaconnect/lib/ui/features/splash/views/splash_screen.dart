import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../data/services/app_version.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common_widgets.dart';

/// Seamless branded launch splash screen matching the native Deep Forest
/// launch window so the official Barangay Kay-Anlog seal appears without flicker.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _animController;
  late final Animation<double> _sealScale;
  late final Animation<double> _contentFade;
  late final Animation<Offset> _contentSlide;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
    );
    _sealScale = Tween<double>(begin: 0.96, end: 1.0).animate(
      CurvedAnimation(parent: _animController, curve: AppMotion.enterCurve),
    );
    _contentFade = CurvedAnimation(
      parent: _animController,
      curve: const Interval(0.15, 1.0, curve: AppMotion.enterCurve),
    );
    _contentSlide = Tween<Offset>(begin: const Offset(0, 0.08), end: Offset.zero).animate(
      CurvedAnimation(
        parent: _animController,
        curve: const Interval(0.15, 1.0, curve: AppMotion.enterCurve),
      ),
    );
    _animController.forward();
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: AppColors.deepForest,
        body: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [AppColors.deepForest, AppColors.forest],
            ),
          ),
          child: SafeArea(
          child: SizedBox.expand(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  const Spacer(flex: 3),
                  ScaleTransition(
                    scale: _sealScale,
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppColors.primary.withValues(alpha: 0.24),
                        border: Border.all(
                          color: AppColors.primarySoft.withValues(alpha: 0.22),
                          width: 1.5,
                        ),
                      ),
                      child: const BrandSeal(size: 112),
                    ),
                  ),
                  const SizedBox(height: 26),
                  FadeTransition(
                    opacity: _contentFade,
                    child: SlideTransition(
                      position: _contentSlide,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                            decoration: BoxDecoration(
                              color: AppColors.primary.withValues(alpha: 0.34),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: AppColors.primarySoft.withValues(alpha: 0.24),
                              ),
                            ),
                            child: Text(
                              'OFFICIAL RESIDENT E-SERVICES',
                              style: AppText.overline.copyWith(
                                color: AppColors.onDarkSubtle,
                                letterSpacing: 1.0,
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),
                          const Text(
                            'Kay-Anlog Connect',
                            textAlign: TextAlign.center,
                            style: AppText.hero,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Barangay Kay-Anlog · Calamba City, Laguna',
                            textAlign: TextAlign.center,
                            style: AppText.body.copyWith(color: AppColors.onDarkMuted),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const Spacer(flex: 3),
                  FadeTransition(
                    opacity: _contentFade,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          width: 136,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(999),
                            child: LinearProgressIndicator(
                              minHeight: 3.5,
                              backgroundColor: AppColors.primary.withValues(alpha: 0.35),
                              color: AppColors.primarySoft,
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          '${AppVersionConfig.displayLabel} · Republic of the Philippines',
                          style: AppText.badge.copyWith(
                            color: AppColors.onDarkMuted.withValues(alpha: 0.8),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        ),
      ),
    );
  }
}
