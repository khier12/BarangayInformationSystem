import 'package:material_ui/material_ui.dart';

import '../../../../data/models/models.dart';
import '../../../../data/repositories/app_controller.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common_widgets.dart';
import 'request_certificate_screen.dart';

class CertificateDetailScreen extends StatelessWidget {
  const CertificateDetailScreen({
    super.key,
    required this.controller,
    required this.service,
    required this.onGoToRequests,
    this.onGoToHome,
  });

  final AppController controller;
  final ServiceCatalogItem service;
  final VoidCallback onGoToRequests;
  final VoidCallback? onGoToHome;

  IconData _categoryIcon(String category) {
    return switch (category.toLowerCase()) {
      'residency' => Icons.home_work_outlined,
      'indigency' => Icons.volunteer_activism_outlined,
      'business' => Icons.storefront_outlined,
      _ => Icons.verified_user_outlined,
    };
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const KayAnlogAppBar(title: 'Certificate Details'),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Deep Forest Document Hero Card (1:1 match to Screens/04_Certificate_Details.png)
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: AppColors.deepForest,
                borderRadius: BorderRadius.circular(18),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.deepForest.withValues(alpha: 0.16),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: AppColors.primary,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(_categoryIcon(service.category), color: AppColors.onDark, size: 22),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              service.type,
                              style: AppText.appBar.copyWith(color: AppColors.onDark),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              service.subtitle,
                              style: AppText.caption.copyWith(color: AppColors.onDarkMuted),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(child: _HeroStat(label: 'DOCUMENT FEE', value: service.feeLabel)),
                      const SizedBox(width: 8),
                      Expanded(child: _HeroStat(label: 'TURNAROUND', value: service.turnaround)),
                      const SizedBox(width: 8),
                      Expanded(child: _HeroStat(label: 'VALIDITY', value: service.validity)),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // Requirements Checklist Card (soft emerald circle checks like Screens/04)
            FigmaCard(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('What You Need to Prepare', style: AppText.section),
                  const SizedBox(height: 14),
                  ...service.requirements.map(
                    (req) => Padding(
                      padding: const EdgeInsets.only(bottom: 11),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 22,
                            height: 22,
                            decoration: const BoxDecoration(
                              color: AppColors.primarySoft,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.check_rounded, color: AppColors.primary, size: 14),
                          ),
                          const SizedBox(width: 10),
                          Expanded(child: Text(req, style: AppText.bodyMuted)),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 14),

            // 3-Step Express Release Process
            FigmaCard(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('3-Step Express Release Process', style: AppText.section),
                  const SizedBox(height: 14),
                  ...List.generate(service.steps.length, (i) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          CircleAvatar(
                            radius: 11,
                            backgroundColor: AppColors.primary,
                            child: Text(
                              '${i + 1}',
                              style: AppText.badge.copyWith(
                                color: AppColors.onDark,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(service.steps[i], style: AppText.bodyMuted),
                          ),
                        ],
                      ),
                    );
                  }),
                ],
              ),
            ),

            const SizedBox(height: 20),

            FilledButton(
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => RequestCertificateScreen(
                      controller: controller,
                      initialType: service.type,
                      onGoToRequests: onGoToRequests,
                      onGoToHome: onGoToHome,
                    ),
                  ),
                );
              },
              child: const Text('Request This Document'),
            ),
            const SizedBox(height: 10),
            OutlinedButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Back to Services'),
            ),
          ],
        ),
      ),
    );
  }
}

class _HeroStat extends StatelessWidget {
  const _HeroStat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.primary,
        borderRadius: BorderRadius.circular(11),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppText.overline.copyWith(color: AppColors.onDarkSubtle, letterSpacing: 0.4),
          ),
          const SizedBox(height: 3),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppText.fieldLabel.copyWith(color: AppColors.onDark),
          ),
        ],
      ),
    );
  }
}
