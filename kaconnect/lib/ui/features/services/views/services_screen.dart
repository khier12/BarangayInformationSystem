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

    final showBlotter = _selectedCategory == 'All' &&
        (q.isEmpty ||
            'blotter mediation lupon dispute complaint'.contains(q) ||
            q.contains('blotter') ||
            q.contains('mediation'));

    return Scaffold(
      body: RefreshIndicator(
        color: AppColors.primary,
        onRefresh: () => widget.controller.refreshAll(),
        child: ListView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.only(bottom: 28),
          children: [
            // Clean Rounded Deep Forest Header (30% secondary brand surface)
            BrandHeroHeader(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Barangay Services',
                    style: AppText.pageTitle.copyWith(color: AppColors.onDark),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Choose a document to view requirements and request online',
                    style: AppText.caption.copyWith(
                      color: AppColors.onDarkMuted,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: _searchController,
                    onChanged: (value) => setState(() => _query = value),
                    textInputAction: TextInputAction.search,
                    style: AppText.body,
                    decoration: InputDecoration(
                      hintText: 'Search clearance, residency, indigency...',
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

            // Category Filter Pills
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: categories.map((cat) {
                  final selected = cat == _selectedCategory;
                  final label = cat == 'All' ? 'All (${services.length})' : cat;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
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

            const SizedBox(height: 16),

            if (filtered.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: FigmaCard(
                  padding: const EdgeInsets.all(22),
                  child: Column(
                    children: [
                      const Icon(Icons.search_off_rounded, color: AppColors.muted, size: 32),
                      const SizedBox(height: 10),
                      const Text('No matching services', style: AppText.cardTitle),
                      const SizedBox(height: 4),
                      Text(
                        _query.isNotEmpty
                            ? 'No results for "$_query".'
                            : 'No documents under "$_selectedCategory".',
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
                  child: _CleanServiceCard(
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

            if (showBlotter) ...[
              const SizedBox(height: 6),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 20),
                child: Text('Dispute & Mediation', style: AppText.section),
              ),
              const SizedBox(height: 10),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: FigmaCard(
                  padding: const EdgeInsets.all(15),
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
                  child: Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: AppColors.primarySoft,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(Icons.gavel_rounded, color: AppColors.primary, size: 22),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Blotter / Mediation Request', style: AppText.cardTitle),
                            const SizedBox(height: 3),
                            Text(
                              'Free · Official Lupon staff verification',
                              style: AppText.caption.copyWith(
                                color: AppColors.primary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Icon(Icons.chevron_right_rounded, color: AppColors.muted, size: 22),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

IconData _serviceIcon(String category) {
  return switch (category.toLowerCase()) {
    'residency' => Icons.home_work_outlined,
    'indigency' => Icons.volunteer_activism_outlined,
    'business' => Icons.storefront_outlined,
    _ => Icons.verified_user_outlined,
  };
}

class _CleanServiceCard extends StatelessWidget {
  const _CleanServiceCard({required this.service, required this.onTap});

  final ServiceCatalogItem service;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final icon = _serviceIcon(service.category);
    final isFree = service.feeAmount <= 0;
    final tone = switch (service.badge.toLowerCase()) {
      'most requested' || 'no fee' => StatusTone.success,
      _ => StatusTone.neutral,
    };

    return FigmaCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 15, 16, 13),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: AppColors.primarySoft,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, color: AppColors.primary, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              service.type,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppText.cardTitle,
                            ),
                          ),
                          const SizedBox(width: 8),
                          StatusBadge(label: service.badge, tone: tone),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        service.summary,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.caption,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: const BoxDecoration(
              color: AppColors.canvas,
              border: Border(top: BorderSide(color: AppColors.border)),
            ),
            child: Row(
              children: [
                Text(
                  isFree ? 'Free' : service.feeLabel,
                  style: AppText.captionBold.copyWith(color: AppColors.primary),
                ),
                const SizedBox(width: 10),
                const Icon(Icons.schedule_outlined, size: 14, color: AppColors.muted),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    service.turnaround,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.caption,
                  ),
                ),
                Text(
                  'Details',
                  style: AppText.badge.copyWith(color: AppColors.primary),
                ),
                const SizedBox(width: 2),
                const Icon(Icons.chevron_right_rounded, color: AppColors.primary, size: 18),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
