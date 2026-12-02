import 'package:material_ui/material_ui.dart';

import '../../../../data/models/models.dart';
import '../../../../data/repositories/app_controller.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common_widgets.dart';
import 'certificate_detail_screen.dart';
import 'request_blotter_screen.dart';

class ServicesScreen extends StatefulWidget {
  const ServicesScreen({
    super.key,
    required this.controller,
    required this.onBackToHome,
    required this.onGoToRequests,
  });

  final AppController controller;
  final VoidCallback onBackToHome;
  final VoidCallback onGoToRequests;

  @override
  State<ServicesScreen> createState() => _ServicesScreenState();
}

class _ServicesScreenState extends State<ServicesScreen> {
  String _selectedCategory = 'All';

  @override
  Widget build(BuildContext context) {
    final services = widget.controller.dashboard?.services ?? const <ServiceCatalogItem>[];
    final categories = ['All', 'Clearance', 'Residency', 'Indigency', 'Business'];
    final filtered = _selectedCategory == 'All'
        ? services
        : services.where((s) => s.category == _selectedCategory).toList();

    return Scaffold(
      appBar: KayAnlogAppBar(
        title: 'Barangay Services',
        showBackButton: true,
        onBack: widget.onBackToHome,
      ),
      body: RefreshIndicator(
        color: AppColors.primary,
        onRefresh: () => widget.controller.refreshAll(),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(0, 14, 0, 24),
          children: [
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 20),
              child: Text(
                'Select an official barangay document to view requirements and request online.',
                style: TextStyle(fontSize: 13, color: AppColors.muted, height: 1.4),
              ),
            ),
            const SizedBox(height: 14),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: categories.map((cat) {
                  final selected = cat == _selectedCategory;
                  final label = cat == 'All' ? 'All (${services.length})' : cat;
                  return Padding(
                    padding: const EdgeInsets.only(right: 10),
                    child: ChoiceChip(
                      label: Text(label),
                      selected: selected,
                      onSelected: (_) => setState(() => _selectedCategory = cat),
                      selectedColor: AppColors.primary,
                      backgroundColor: AppColors.surface,
                      materialTapTargetSize: MaterialTapTargetSize.padded,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      labelStyle: TextStyle(
                        color: selected ? Colors.white : AppColors.muted,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                      side: BorderSide(color: selected ? AppColors.primary : AppColors.border),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
                      showCheckmark: false,
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 16),
            ...filtered.map(
              (svc) => Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                child: _ServiceCard(
                  service: svc,
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => CertificateDetailScreen(
                          controller: widget.controller,
                          service: svc,
                          onGoToRequests: widget.onGoToRequests,
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 6, 20, 0),
              child: FigmaCard(
                padding: const EdgeInsets.all(16),
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => RequestBlotterScreen(
                        controller: widget.controller,
                        onGoToRequests: widget.onGoToRequests,
                      ),
                    ),
                  );
                },
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Blotter / Mediation Request',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: AppColors.ink,
                            ),
                          ),
                        ),
                        StatusBadge(label: 'Lupon', tone: StatusTone.warning),
                      ],
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Submit an official barangay blotter complaint for staff verification and mediation scheduling.',
                      style: TextStyle(fontSize: 12.5, color: AppColors.muted, height: 1.4),
                    ),
                    const SizedBox(height: 12),
                    const Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Fee: FREE · Staff verification',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primary,
                          ),
                        ),
                        Icon(Icons.chevron_right_rounded, color: AppColors.primary, size: 22),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ServiceCard extends StatelessWidget {
  const _ServiceCard({required this.service, required this.onTap});

  final ServiceCatalogItem service;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tone = switch (service.badge.toLowerCase()) {
      'most requested' => StatusTone.success,
      'no fee' => StatusTone.warning,
      'standard' => StatusTone.info,
      _ => StatusTone.neutral,
    };

    return FigmaCard(
      padding: const EdgeInsets.all(16),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  service.type,
                  style: const TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.ink,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              StatusBadge(label: service.badge, tone: tone),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            service.summary,
            style: const TextStyle(fontSize: 12.5, color: AppColors.muted, height: 1.4),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Fee: ${service.feeLabel} · ${service.turnaround} release',
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primary,
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: AppColors.primary, size: 22),
            ],
          ),
        ],
      ),
    );
  }
}
