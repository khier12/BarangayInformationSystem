import 'package:material_ui/material_ui.dart';

import '../../../../data/models/models.dart';
import '../../../../data/repositories/app_controller.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../incidents/views/report_incident_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({
    super.key,
    required this.controller,
    required this.onNavigateTab,
    required this.onOpenRequestDetail,
  });

  final AppController controller;
  final void Function(int tabIndex) onNavigateTab;
  final void Function(ServiceRequestModel request) onOpenRequestDetail;

  void _showNotificationsSheet(BuildContext context) {
    final requests = controller.requests;
    final incidents = controller.incidents;
    final recentItems = <({
      String title,
      String subtitle,
      String status,
      IconData icon,
      Color iconBg,
      Color iconColor,
      VoidCallback onTap,
    })>[
      for (final r in requests.take(5))
        (
          title: r.title,
          subtitle: r.isAwaitingPayment
              ? 'Fee payable (${r.feeLabel}) · Ref #${r.referenceNumber}'
              : 'Status: ${r.status} · ${formatShortDate(r.updatedAt ?? r.createdAt)}',
          status: r.status,
          icon: r.isCertificate ? Icons.description_outlined : Icons.gavel_rounded,
          iconBg: r.isCertificate ? AppColors.primarySoft : AppColors.amberSoft,
          iconColor: r.isCertificate ? AppColors.primary : AppColors.amberDark,
          onTap: () {
            Navigator.of(context).pop();
            onOpenRequestDetail(r);
          },
        ),
      for (final inc in incidents.take(3))
        (
          title: 'Incident Report (${inc.categoryLabel})',
          subtitle: inc.updates.isNotEmpty
              ? inc.updates.first.message
              : '${inc.location} · ${formatShortDate(inc.createdAt)}',
          status: inc.status,
          icon: Icons.report_problem_outlined,
          iconBg: AppColors.dangerSoft,
          iconColor: AppColors.danger,
          onTap: () {
            Navigator.of(context).pop();
            onNavigateTab(2);
          },
        ),
    ];

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.62,
        maxChildSize: 0.9,
        builder: (_, scroll) => ListView(
          controller: scroll,
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Recent Updates', style: AppText.appBar),
                      SizedBox(height: 2),
                      Text('Latest status of your requests and reports', style: AppText.caption),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  tooltip: 'Refresh updates',
                  onPressed: () {
                    controller.refreshAll();
                    Navigator.of(ctx).pop();
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Refreshing latest barangay updates...')),
                    );
                  },
                  icon: const Icon(Icons.refresh_rounded, color: AppColors.primary),
                  style: IconButton.styleFrom(
                    backgroundColor: AppColors.primarySoft,
                    minimumSize: const Size(44, 44),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (recentItems.isEmpty)
              FigmaCard(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        color: AppColors.primarySoft,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Icon(Icons.notifications_none_rounded, color: AppColors.primary, size: 26),
                    ),
                    const SizedBox(height: 12),
                    const Text("You're all caught up", style: AppText.cardTitle),
                    const SizedBox(height: 4),
                    const Text(
                      'Status updates for your certificates, payments, and incident reports will appear here.',
                      textAlign: TextAlign.center,
                      style: AppText.caption,
                    ),
                  ],
                ),
              )
            else
              ...recentItems.map(
                (item) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: FigmaCard(
                    padding: const EdgeInsets.all(14),
                    onTap: item.onTap,
                    child: Row(
                      children: [
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: item.iconBg,
                            borderRadius: BorderRadius.circular(11),
                          ),
                          child: Icon(item.icon, color: item.iconColor, size: 21),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppText.cardTitle,
                              ),
                              const SizedBox(height: 3),
                              Text(
                                item.subtitle,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: AppText.caption,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        StatusBadge(label: item.status),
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

  @override
  Widget build(BuildContext context) {
    final dash = controller.dashboard;
    final user = controller.user;
    final resident = user?.resident;
    final activeReq = dash?.activeRequest;
    final activeCount =
        (dash?.requestCounts['pending'] ?? 0) + (dash?.requestCounts['awaiting_payment'] ?? 0);
    final hasAttention = activeCount > 0 || controller.incidents.any((i) => i.status != 'Resolved');

    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: () => controller.refreshAll(),
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          // Deep Forest Hero Header with smooth rounded bottom corners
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
                            'Magandang araw, ${user?.firstName ?? 'Resident'}!',
                            style: AppText.pageTitle.copyWith(color: AppColors.onDark),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            resident?.household != null
                                ? '${resident!.address} · Verified Resident (${resident.household!.householdNumber})'
                                : (resident?.address ?? 'Verified Resident · Barangay Kay-Anlog'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.caption.copyWith(color: AppColors.onDarkMuted, fontWeight: FontWeight.w500),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Material(
                      color: AppColors.primary,
                      borderRadius: BorderRadius.circular(13),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(13),
                        onTap: () => _showNotificationsSheet(context),
                        child: SizedBox(
                          width: 48,
                          height: 48,
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              const Icon(
                                Icons.notifications_none_rounded,
                                color: AppColors.onDark,
                                size: 24,
                              ),
                              if (hasAttention)
                                Positioned(
                                  top: 11,
                                  right: 11,
                                  child: Container(
                                    width: 9,
                                    height: 9,
                                    decoration: BoxDecoration(
                                      color: AppColors.amber,
                                      shape: BoxShape.circle,
                                      border: Border.all(color: AppColors.primary, width: 1.5),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Material(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(12),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => onNavigateTab(1),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 48),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                        child: Row(
                          children: [
                            const Icon(Icons.search_rounded, color: AppColors.hint, size: 20),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'Search clearances, forms, or requests...',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppText.bodyMuted.copyWith(color: AppColors.hint),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          if (controller.error != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.dangerSoft,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  controller.error!,
                  style: AppText.caption.copyWith(color: AppColors.danger),
                ),
              ),
            ),

          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Quick Barangay Services', style: AppText.section),
                const SizedBox(height: 12),

                // 2x2 Quick Services Grid (1:1 match to Screens/02_Home_Dashboard.png)
                GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  childAspectRatio: 1.18,
                  children: [
                    _QuickTile(
                      icon: Icons.description_outlined,
                      iconBg: AppColors.primarySoft,
                      iconColor: AppColors.primary,
                      title: 'Certificates',
                      subtitle: 'Clearance & IDs',
                      onTap: () => onNavigateTab(1),
                    ),
                    _QuickTile(
                      icon: Icons.schedule_rounded,
                      iconBg: AppColors.infoSoft,
                      iconColor: AppColors.info,
                      title: 'Track Status',
                      subtitle: '$activeCount active request${activeCount == 1 ? '' : 's'}',
                      onTap: () => onNavigateTab(2),
                    ),
                    _QuickTile(
                      icon: Icons.gpp_maybe_outlined,
                      iconBg: AppColors.amberSoft,
                      iconColor: AppColors.amberDark,
                      title: 'Report Issue',
                      subtitle: 'Blotter & Tanod',
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => ReportIncidentScreen(
                              controller: controller,
                              onGoToRequests: () => onNavigateTab(2),
                              onGoToHome: () => onNavigateTab(0),
                            ),
                          ),
                        );
                      },
                    ),
                    _QuickTile(
                      icon: Icons.badge_outlined,
                      iconBg: AppColors.primarySoft,
                      iconColor: AppColors.primary,
                      title: 'My Digital ID',
                      subtitle: resident?.residentCode ?? 'Verified ID',
                      onTap: () => onNavigateTab(3),
                    ),
                  ],
                ),

                const SizedBox(height: 22),

                // Active Request Header
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Active Request',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.section,
                      ),
                    ),
                    TextButton(
                      onPressed: () => onNavigateTab(2),
                      style: TextButton.styleFrom(
                        minimumSize: const Size(48, 44),
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                      ),
                      child: Text(
                        'View all →',
                        style: AppText.fieldLabel.copyWith(color: AppColors.primary),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),

                if (activeReq != null)
                  _ActiveRequestCard(
                    request: activeReq,
                    onTap: () => onOpenRequestDetail(activeReq),
                  )
                else
                  FigmaCard(
                    borderColor: AppColors.primaryBorder,
                    borderWidth: 1.3,
                    padding: const EdgeInsets.all(16),
                    onTap: () => onNavigateTab(1),
                    child: Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: AppColors.primarySoft,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(Icons.check_circle_outline_rounded, color: AppColors.primary),
                        ),
                        const SizedBox(width: 12),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('No Active Requests', style: AppText.cardTitle),
                              SizedBox(height: 2),
                              Text(
                                'Need a Barangay Clearance or Certificate? Tap here to request online.',
                                style: AppText.caption,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                const SizedBox(height: 14),

                // Barangay Advisory Card (1:1 match to Screens/02_Home_Dashboard.png)
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.primarySoft,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.primaryBorder),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('BARANGAY KAY-ANLOG ADVISORY', style: AppText.overline),
                      const SizedBox(height: 6),
                      const Text(
                        'Barangay Kay-Anlog Online E-Services Active',
                        style: AppText.cardTitle,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Bring your Kay-Anlog Digital ID for priority lane at Window 2. Serving ${dash?.totalResidents ?? 0} registered residents across ${dash?.totalHouseholds ?? 0} households.',
                        style: AppText.caption,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickTile extends StatelessWidget {
  const _QuickTile({
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return FigmaCard(
      padding: const EdgeInsets.all(15),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(icon, color: iconColor, size: 22),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.cardTitle,
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.caption,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ActiveRequestCard extends StatelessWidget {
  const _ActiveRequestCard({required this.request, required this.onTap});

  final ServiceRequestModel request;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final progress = (request.progressStep / 3).clamp(0.32, 1.0);
    final needsPay = request.isAwaitingPayment;

    return FigmaCard(
      borderColor: needsPay ? AppColors.amber : AppColors.primaryBorder,
      borderWidth: 1.4,
      padding: const EdgeInsets.all(16),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  request.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.cardTitle.copyWith(fontWeight: FontWeight.w800),
                ),
              ),
              const SizedBox(width: 8),
              StatusBadge(label: request.status),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            'Ref #${request.referenceNumber} · ${request.feeLabel}',
            style: AppText.caption,
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 7,
              backgroundColor: AppColors.surfaceMuted,
              valueColor: AlwaysStoppedAnimation<Color>(
                needsPay ? AppColors.amber : AppColors.primary,
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Icon(
                needsPay ? Icons.payments_outlined : Icons.qr_code_2_rounded,
                size: 16,
                color: needsPay ? AppColors.amberDark : AppColors.primary,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  needsPay
                      ? 'Tap to settle fee (${request.feeLabel}) & view QR Pass'
                      : 'Tap to view progress & Digital QR Pass',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.captionBold.copyWith(
                    color: needsPay ? AppColors.amberDark : AppColors.primary,
                  ),
                ),
              ),
              Icon(
                Icons.arrow_forward_rounded,
                size: 16,
                color: needsPay ? AppColors.amberDark : AppColors.primary,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
