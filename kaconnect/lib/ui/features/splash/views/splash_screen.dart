import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../data/services/app_version.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common_widgets.dart';

/// Branded launch splash screen shown seamlessly after the native Deep Forest
/// launch window while the app restores resident session state.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _animController;
  late final Animation<double> _fade;
  late final Animation<double> _scale;
  late final Animation<Offset> _slide;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 620),
    );
    _fade = CurvedAnimation(parent: _animController, curve: Curves.easeOutCubic);
    _scale = Tween<double>(begin: 0.90, end: 1.0).animate(
      CurvedAnimation(parent: _animController, curve: Curves.easeOutBack),
    );
    _slide = Tween<Offset>(begin: const Offset(0, 0.08), end: Offset.zero).animate(
      CurvedAnimation(parent: _animController, curve: Curves.easeOutCubic),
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
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
            child: Column(
              children: [
                const Spacer(flex: 3),
                FadeTransition(
                  opacity: _fade,
                  child: SlideTransition(
                    position: _slide,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ScaleTransition(
                          scale: _scale,
                          child: Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: AppColors.primary.withValues(alpha: 0.22),
                              border: Border.all(
                                color: AppColors.primarySoft.withValues(alpha: 0.18),
                                width: 1.5,
                              ),
                            ),
                            child: const BrandSeal(size: 98),
                          ),
                        ),
                        const SizedBox(height: 24),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                          decoration: BoxDecoration(
                            color: AppColors.primary.withValues(alpha: 0.32),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: AppColors.primarySoft.withValues(alpha: 0.22),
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
                  opacity: _fade,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.3,
                          color: AppColors.primarySoft,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        'Preparing your resident portal...',
                        style: AppText.caption.copyWith(color: AppColors.onDarkSubtle),
                      ),
                      const SizedBox(height: 18),
                      Text(
                        '${AppVersionConfig.displayLabel} · Republic of the Philippines',
                        style: AppText.badge.copyWith(
                          color: AppColors.onDarkMuted.withValues(alpha: 0.78),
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
    );
  }
}
