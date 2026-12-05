import 'package:material_ui/material_ui.dart';

import '../../../../data/models/models.dart';
import '../../../../data/repositories/app_controller.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../incidents/views/report_incident_screen.dart';
import '../../services/views/request_blotter_screen.dart';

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
              : 'Status: ${r.displayStatus} · ${formatShortDate(r.updatedAt ?? r.createdAt)}',
          status: r.displayStatus,
          icon: r.isCertificate ? Icons.description_outlined : Icons.gavel_rounded,
          iconBg: r.isForPickup
              ? AppColors.infoSoft
              : (r.isAwaitingPayment || r.status == 'Pending'
                  ? AppColors.amberSoft
                  : AppColors.primarySoft),
          iconColor: r.isForPickup
              ? AppColors.info
              : (r.isAwaitingPayment || r.status == 'Pending'
                  ? AppColors.amberDark
                  : AppColors.primary),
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
    final forPickupOrBlotterCount =
        controller.requests.where((r) => r.isForPickup || r.hasActiveBlotter).length;
    final activeCount = (dash?.requestCounts['pending'] ?? 0) +
        (dash?.requestCounts['awaiting_payment'] ?? 0) +
        forPickupOrBlotterCount;
    final hasAttention = activeCount > 0 || controller.incidents.any((i) => i.status != 'Resolved' && i.status != 'Closed');

    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: () => controller.refreshAll(),
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          // Unified Deep Forest Digital Resident ID Hero Header
          BrandHeroHeader(
            bottomPadding: 20,
            onTap: () => showDigitalResidentIdDialog(context, user),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          const BrandSeal(size: 24),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              'BARANGAY KAY-ANLOG DIGITAL ID',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppText.overline.copyWith(
                                color: AppColors.onDarkMuted,
                                letterSpacing: 0.7,
                              ),
                            ),
                          ),
                        ],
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
                        'Verified',
                        style: AppText.badge.copyWith(
                          color: AppColors.primary,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Material(
                      color: AppColors.onDark.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(12),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => _showNotificationsSheet(context),
                        child: SizedBox(
                          width: 40,
                          height: 40,
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              const Icon(
                                Icons.notifications_none_rounded,
                                color: AppColors.onDark,
                                size: 22,
                              ),
                              if (hasAttention)
                                Positioned(
                                  top: 8,
                                  right: 8,
                                  child: Container(
                                    width: 8,
                                    height: 8,
                                    decoration: BoxDecoration(
                                      color: AppColors.amber,
                                      shape: BoxShape.circle,
                                      border: Border.all(color: AppColors.deepForest, width: 1.4),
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
                Row(
                  children: [
                    CircleAvatar(
                      radius: 26,
                      backgroundColor: AppColors.primary,
                      child: Text(
                        resident?.initials ?? 'KA',
                        style: AppText.appBar.copyWith(color: AppColors.onDark),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Magandang araw, ${user?.firstName ?? 'Resident'}!',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.pageTitle.copyWith(color: AppColors.onDark),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            '${resident?.residentCode ?? 'RES-VERIFIED'} · ${(resident?.isVoter ?? false) ? 'Registered Voter' : 'Resident'}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.caption.copyWith(color: AppColors.onDarkSubtle),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            resident?.address ?? 'Barangay Kay-Anlog, Calamba City',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.caption.copyWith(color: AppColors.onDarkMuted),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Material(
                      color: AppColors.primary,
                      borderRadius: BorderRadius.circular(14),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () => showDigitalResidentIdDialog(context, user),
                        child: Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: AppColors.onDark.withValues(alpha: 0.18),
                            ),
                          ),
                          child: const Icon(
                            Icons.qr_code_2_rounded,
                            color: AppColors.onDark,
                            size: 24,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                  decoration: BoxDecoration(
                    color: AppColors.onDark.withValues(alpha: 0.09),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: AppColors.onDark.withValues(alpha: 0.12),
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.verified_rounded,
                        color: AppColors.onDarkSubtle,
                        size: 16,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Tap card to present your Digital Resident QR ID',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.caption.copyWith(
                            color: AppColors.onDarkSubtle,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                      const Icon(
                        Icons.chevron_right_rounded,
                        color: AppColors.onDarkMuted,
                        size: 18,
                      ),
                    ],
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
                      title: 'Certificates',
                      subtitle: 'Clearance & IDs',
                      onTap: () => onNavigateTab(1),
                    ),
                    _QuickTile(
                      icon: Icons.schedule_rounded,
                      title: 'Track Status',
                      subtitle: '$activeCount active request${activeCount == 1 ? '' : 's'}',
                      onTap: () => onNavigateTab(2),
                    ),
                    _QuickTile(
                      icon: Icons.gpp_maybe_outlined,
                      iconBg: AppColors.dangerSoft,
                      iconColor: AppColors.danger,
                      title: 'Report Issue',
                      subtitle: 'Online Sumbong · Tanod',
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
                      icon: Icons.gavel_rounded,
                      title: 'File a Blotter',
                      subtitle: 'Mediation & Lupon',
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => RequestBlotterScreen(
                              controller: controller,
                              onGoToRequests: () => onNavigateTab(2),
                              onGoToHome: () => onNavigateTab(0),
                            ),
                          ),
                        );
                      },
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

                // Barangay Advisory Bulletin Card
                FigmaCard(
                  color: AppColors.primarySoft,
                  borderColor: AppColors.primaryBorder,
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 30,
                            height: 30,
                            decoration: BoxDecoration(
                              color: AppColors.primary,
                              borderRadius: BorderRadius.circular(9),
                            ),
                            child: const Icon(
                              Icons.verified_rounded,
                              color: AppColors.onDark,
                              size: 16,
                            ),
                          ),
                          const SizedBox(width: 10),
                          const Expanded(
                            child: Text(
                              'BARANGAY KAY-ANLOG ADVISORY',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppText.overline,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      const Text(
                        'Barangay Kay-Anlog Online E-Services Active',
                        style: AppText.cardTitle,
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Present your Digital Resident ID QR at Window 2 for priority certificate claiming.',
                        style: AppText.caption,
                      ),
                      if ((dash?.totalResidents ?? 0) > 0 || (dash?.totalHouseholds ?? 0) > 0) ...[
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            _StatPill(
                              icon: Icons.person_outline_rounded,
                              label: '${dash?.totalResidents ?? 0} Residents',
                            ),
                            _StatPill(
                              icon: Icons.home_work_outlined,
                              label: '${dash?.totalHouseholds ?? 0} Households',
                            ),
                          ],
                        ),
                      ],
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
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.iconBg = AppColors.primarySoft,
    this.iconColor = AppColors.primary,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final Color iconBg;
  final Color iconColor;

  @override
  Widget build(BuildContext context) {
    return FigmaCard(
      padding: const EdgeInsets.all(15),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: iconBg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: iconColor, size: 22),
              ),
              const Spacer(),
              const Icon(Icons.chevron_right_rounded, color: AppColors.hint, size: 19),
            ],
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

class _StatPill extends StatelessWidget {
  const _StatPill({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppColors.primaryBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: AppColors.primary),
          const SizedBox(width: 5),
          Text(
            label,
            style: AppText.badge.copyWith(color: AppColors.ink),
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
    final (footerBg, footerFg) = needsPay
        ? (AppColors.amberSoft, AppColors.amberDark)
        : (request.isForPickup
            ? (AppColors.infoSoft, AppColors.info)
            : (AppColors.primarySoft, AppColors.primary));
    final ctaText = request.isBlotter
        ? (request.blotter?.hearingAt != null && request.hasActiveBlotter
            ? 'Hearing: ${formatCompactDate(request.blotter!.hearingAt)} · View updates'
            : (request.blotter != null
                ? 'Case #${request.blotter!.id} · ${request.blotter!.statusLabel}'
                : 'Waiting for staff review · View details'))
        : (needsPay
            ? 'Settle fee (${request.feeLabel}) & view QR Pass'
            : (request.isReleased
                ? 'Claimed at Window 2 · View receipt'
                : (request.isForPickup
                    ? 'Ready at Window 2 · View QR Pass'
                    : 'View Digital QR Pass & timeline')));

    return FigmaCard(
      borderColor: AppColors.primaryBorder,
      borderWidth: 1.3,
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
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
                    StatusBadge(label: request.displayStatus),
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
                    valueColor: AlwaysStoppedAnimation<Color>(footerFg),
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
            decoration: BoxDecoration(
              color: footerBg,
              border: Border(
                top: BorderSide(color: footerFg.withValues(alpha: 0.14)),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    ctaText,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.captionBold.copyWith(color: footerFg),
                  ),
                ),
                const SizedBox(width: 8),
                Icon(Icons.arrow_forward_rounded, size: 16, color: footerFg),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
