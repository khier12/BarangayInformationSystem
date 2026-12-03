import 'package:material_ui/material_ui.dart';

import '../../../../data/models/models.dart';
import '../../../../data/repositories/app_controller.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../incidents/views/report_incident_screen.dart';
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
  final _searchController = TextEditingController();
  String _selectedCategory = 'All';
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _clearSearch() {
    _searchController.clear();
    setState(() {
      _query = '';
      _selectedCategory = 'All';
    });
  }

  @override
  Widget build(BuildContext context) {
    final services = widget.controller.dashboard?.services ?? const <ServiceCatalogItem>[];
    final categories = ['All', 'Clearance', 'Residency', 'Indigency', 'Business'];
    final q = _query.trim().toLowerCase();

    final filtered = services.where((s) {
      final matchesCat = _selectedCategory == 'All' || s.category == _selectedCategory;
      if (!matchesCat) return false;
      if (q.isEmpty) return true;
      return s.type.toLowerCase().contains(q) ||
          s.category.toLowerCase().contains(q) ||
          s.summary.toLowerCase().contains(q) ||
          s.subtitle.toLowerCase().contains(q);
    }).toList();

    final showCommunitySection = _selectedCategory == 'All' &&
        (q.isEmpty ||
            'blotter mediation lupon dispute complaint incident report tanod'.contains(q) ||
            q.contains('blotter') ||
            q.contains('incident') ||
            q.contains('report') ||
            q.contains('mediation'));

    return Scaffold(
      body: RefreshIndicator(
        color: AppColors.primary,
        onRefresh: () => widget.controller.refreshAll(),
        child: ListView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.only(bottom: 28),
          children: [
            // Rounded Deep Forest Hero Header (cohesive with Home Dashboard)
            Container(
              decoration: BoxDecoration(
                color: AppColors.deepForest,
                borderRadius: const BorderRadius.only(
                  bottomLeft: Radius.circular(24),
                  bottomRight: Radius.circular(24),
                ),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.deepForest.withValues(alpha: 0.14),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              padding: EdgeInsets.fromLTRB(
                20,
                MediaQuery.of(context).padding.top + 18,
                20,
                20,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Barangay Services',
                              style: AppText.pageTitle.copyWith(color: AppColors.onDark),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Official certificates, clearances & community filing',
                              style: AppText.caption.copyWith(
                                color: AppColors.onDarkMuted,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      const BrandSeal(size: 44),
                    ],
                  ),
                  const SizedBox(height: 16),
                  // Live Service Search Bar
                  TextField(
                    controller: _searchController,
                    onChanged: (value) => setState(() => _query = value),
                    textInputAction: TextInputAction.search,
                    style: AppText.body,
                    decoration: InputDecoration(
                      hintText: 'Search clearance, residency, indigency, blotter...',
                      hintStyle: AppText.bodyMuted.copyWith(color: AppColors.hint),
                      filled: true,
                      fillColor: AppColors.surface,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                      prefixIcon: const Icon(Icons.search_rounded, color: AppColors.hint, size: 20),
                      suffixIcon: _query.isNotEmpty
                          ? IconButton(
                              tooltip: 'Clear search',
                              onPressed: () {
                                _searchController.clear();
                                setState(() => _query = '');
                              },
                              icon: const Icon(Icons.close_rounded, color: AppColors.muted, size: 20),
                            )
                          : null,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(13),
                        borderSide: BorderSide.none,
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(13),
                        borderSide: BorderSide.none,
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(13),
                        borderSide: const BorderSide(color: AppColors.primaryBorder, width: 1.5),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // Horizontal Category Filter Pills
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: categories.map((cat) {
                  final selected = cat == _selectedCategory;
                  final count = cat == 'All'
                      ? services.length
                      : services.where((s) => s.category == cat).length;
                  final label = cat == 'All' ? 'All ($count)' : cat;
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
                      labelStyle: AppText.captionBold.copyWith(
                        color: selected ? AppColors.onDark : AppColors.muted,
                      ),
                      side: BorderSide(color: selected ? AppColors.primary : AppColors.border),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
                      showCheckmark: false,
                    ),
                  );
                }).toList(),
              ),
            ),

            const SizedBox(height: 18),

            // Certificates & Clearances Section Header
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Certificates & Clearances',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.section,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.primarySoft,
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Text(
                      '${filtered.length} available',
                      style: AppText.badge.copyWith(color: AppColors.primary),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            if (filtered.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: FigmaCard(
                  padding: const EdgeInsets.all(22),
                  child: Column(
                    children: [
                      Container(
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(
                          color: AppColors.surfaceMuted,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Icon(Icons.search_off_rounded, color: AppColors.muted, size: 26),
                      ),
                      const SizedBox(height: 12),
                      const Text('No matching certificates', style: AppText.cardTitle),
                      const SizedBox(height: 4),
                      Text(
                        _query.isNotEmpty
                            ? 'We could not find any service matching "$_query".'
                            : 'No services listed under "$_selectedCategory" yet.',
                        textAlign: TextAlign.center,
                        style: AppText.caption,
                      ),
                      const SizedBox(height: 14),
                      OutlinedButton(
                        onPressed: _clearSearch,
                        child: const Text('Show All Services'),
                      ),
                    ],
                  ),
                ),
              )
            else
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
                            onGoToHome: widget.onBackToHome,
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),

            if (showCommunitySection) ...[
              const SizedBox(height: 10),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 20),
                child: Text('Community & Dispute Filing', style: AppText.section),
              ),
              const SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                child: _ActionServiceCard(
                  icon: Icons.gavel_rounded,
                  iconBg: AppColors.amberSoft,
                  iconColor: AppColors.amberDark,
                  title: 'Blotter / Mediation Request',
                  badgeLabel: 'Lupon',
                  badgeTone: StatusTone.warning,
                  description:
                      'Submit an official barangay blotter complaint for staff verification and mediation scheduling.',
                  metaLeftIcon: Icons.payments_outlined,
                  metaLeftLabel: 'FREE',
                  metaRightIcon: Icons.verified_outlined,
                  metaRightLabel: 'Staff verification',
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => RequestBlotterScreen(
                          controller: widget.controller,
                          onGoToRequests: widget.onGoToRequests,
                          onGoToHome: widget.onBackToHome,
                        ),
                      ),
                    );
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                child: _ActionServiceCard(
                  icon: Icons.campaign_outlined,
                  iconBg: AppColors.dangerSoft,
                  iconColor: AppColors.danger,
                  title: 'Report a Community Incident',
                  badgeLabel: '24/7 Tanod',
                  badgeTone: StatusTone.danger,
                  description:
                      'Report noise complaints, streetlight issues, or urgent safety concerns with optional photo evidence.',
                  metaLeftIcon: Icons.shield_outlined,
                  metaLeftLabel: 'Confidential option',
                  metaRightIcon: Icons.bolt_rounded,
                  metaRightLabel: 'Direct dispatch',
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => ReportIncidentScreen(
                          controller: widget.controller,
                          onGoToRequests: widget.onGoToRequests,
                          onGoToHome: widget.onBackToHome,
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],

            // Compact Barangay Hall Claiming Guide
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 6, 20, 0),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.primarySoft,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.primaryBorder),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.location_city_rounded, color: AppColors.primary, size: 18),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Claiming at Barangay Hall',
                            style: AppText.captionBold.copyWith(color: AppColors.primary),
                          ),
                          const SizedBox(height: 2),
                          const Text(
                            'Approved certificates can be claimed at Window 2 (Mon–Fri, 8:00 AM – 5:00 PM) with your Digital QR Pass.',
                            style: AppText.caption,
                          ),
                        ],
                      ),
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

(IconData, Color, Color) _serviceVisual(String category) {
  return switch (category.toLowerCase()) {
    'residency' => (Icons.home_work_outlined, AppColors.infoSoft, AppColors.info),
    'indigency' => (Icons.volunteer_activism_outlined, AppColors.amberSoft, AppColors.amberDark),
    'business' => (Icons.storefront_outlined, AppColors.primarySoft, AppColors.primary),
    _ => (Icons.verified_user_outlined, AppColors.primarySoft, AppColors.primary),
  };
}

class _ServiceCard extends StatelessWidget {
  const _ServiceCard({required this.service, required this.onTap});

  final ServiceCatalogItem service;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (icon, iconBg, iconColor) = _serviceVisual(service.category);
    final tone = switch (service.badge.toLowerCase()) {
      'most requested' => StatusTone.success,
      'no fee' => StatusTone.warning,
      'standard' => StatusTone.info,
      _ => StatusTone.neutral,
    };

    return _ActionServiceCard(
      icon: icon,
      iconBg: iconBg,
      iconColor: iconColor,
      title: service.type,
      badgeLabel: service.badge,
      badgeTone: tone,
      description: service.summary,
      metaLeftIcon: Icons.payments_outlined,
      metaLeftLabel: service.feeAmount <= 0 ? 'FREE' : service.feeLabel,
      metaRightIcon: Icons.schedule_rounded,
      metaRightLabel: service.turnaround,
      onTap: onTap,
    );
  }
}

class _ActionServiceCard extends StatelessWidget {
  const _ActionServiceCard({
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.title,
    required this.badgeLabel,
    required this.badgeTone,
    required this.description,
    required this.metaLeftIcon,
    required this.metaLeftLabel,
    required this.metaRightIcon,
    required this.metaRightLabel,
    required this.onTap,
  });

  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String title;
  final String badgeLabel;
  final StatusTone badgeTone;
  final String description;
  final IconData metaLeftIcon;
  final String metaLeftLabel;
  final IconData metaRightIcon;
  final String metaRightLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return FigmaCard(
      padding: const EdgeInsets.all(16),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: iconBg,
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(icon, color: iconColor, size: 23),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(title, style: AppText.cardTitle),
                        ),
                        const SizedBox(width: 8),
                        StatusBadge(label: badgeLabel, tone: badgeTone),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Text(
                      description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.caption,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Divider(height: 1, color: AppColors.border),
          ),
          Row(
            children: [
              Expanded(
                child: Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    _MetaPill(
                      icon: metaLeftIcon,
                      label: metaLeftLabel,
                      highlight: true,
                    ),
                    _MetaPill(
                      icon: metaRightIcon,
                      label: metaRightLabel,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: AppColors.primarySoft,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.arrow_forward_rounded, color: AppColors.primary, size: 18),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MetaPill extends StatelessWidget {
  const _MetaPill({
    required this.icon,
    required this.label,
    this.highlight = false,
  });

  final IconData icon;
  final String label;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: highlight ? AppColors.primarySoft : AppColors.surfaceMuted,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: 13,
            color: highlight ? AppColors.primary : AppColors.muted,
          ),
          const SizedBox(width: 5),
          Text(
            label,
            style: AppText.badge.copyWith(
              color: highlight ? AppColors.primary : AppColors.muted,
            ),
          ),
        ],
      ),
    );
  }
}
