import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../data/models/models.dart';
import '../../../../data/repositories/app_controller.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../incidents/views/report_incident_screen.dart';
import '../../requests/views/requests_screen.dart';
import '../../services/views/request_blotter_screen.dart';
import '../widgets/civic_safety_widgets.dart';

export '../widgets/civic_safety_widgets.dart' show showCivicSafetyAlertSheet;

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
    final advisories = controller.dashboard?.advisories ?? const <BarangayAdvisoryModel>[];
    final requests = controller.requests;
    final incidents = controller.incidents;
    final recentItems = <({
      String title,
      String subtitle,
      String status,
      StatusTone? tone,
      IconData icon,
      Color iconBg,
      Color iconColor,
      VoidCallback onTap,
    })>[
      for (final adv in advisories.take(3))
        (
          title: adv.title,
          subtitle: adv.message,
          status: adv.severityLabel,
          tone: toneForSafetyLevel(adv.severity),
          icon: Icons.volume_up_outlined,
          iconBg: adv.isUrgent ? AppColors.dangerSoft : AppColors.amberSoft,
          iconColor: adv.isUrgent ? AppColors.danger : AppColors.amberDark,
          onTap: () {
            Navigator.of(context).pop();
            showCivicSafetyAlertSheet(context, controller);
          },
        ),
      for (final r in requests.take(5))
        (
          title: r.title,
          subtitle: r.isAwaitingPayment
              ? 'Fee payable (${r.feeLabel}) · Ref #${r.referenceNumber}'
              : 'Status: ${r.displayStatus} · ${formatShortDate(r.updatedAt ?? r.createdAt)}',
          status: r.displayStatus,
          tone: null,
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
          title: 'Online Sumbong (${inc.categoryLabel})',
          subtitle: inc.updates.isNotEmpty
              ? inc.updates.first.message
              : '${inc.location} · ${formatShortDate(inc.createdAt)}',
          status: inc.status,
          tone: null,
          icon: Icons.report_problem_outlined,
          iconBg: AppColors.dangerSoft,
          iconColor: AppColors.danger,
          onTap: () {
            Navigator.of(context).pop();
            showIncidentDetailSheet(context, controller, inc);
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
                        StatusBadge(label: item.status, tone: item.tone),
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
    final hasAwaitingPayment = controller.requests.any((r) => r.isAwaitingPayment);
    final hasAttention = activeCount > 0 ||
        (dash?.advisories.isNotEmpty ?? false) ||
        controller.incidents.any((i) => i.status != 'Resolved' && i.status != 'Closed');
    final isInitialLoading = dash == null && controller.isLoadingDashboard;

    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: () => refreshDataAndCheckUpdates(context, controller),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.zero,
        children: [
          // Clean Deep Forest Resident Greeting Hero Header (30% brand anchor)
          BrandHeroHeader(
            bottomPadding: 20,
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
                              'KAY-ANLOG CONNECT',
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
                    Semantics(
                      button: true,
                      label: 'Show Digital Resident ID QR',
                      child: Material(
                        color: AppColors.onDark.withValues(alpha: 0.13),
                        borderRadius: BorderRadius.circular(12),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () {
                            HapticFeedback.selectionClick();
                            showDigitalResidentIdDialog(context, user);
                          },
                          child: const SizedBox(
                            width: 44,
                            height: 44,
                            child: Icon(
                              Icons.qr_code_2_rounded,
                              color: AppColors.onDark,
                              size: 21,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Semantics(
                      button: true,
                      label: hasAttention ? 'Recent updates, new items available' : 'Recent updates',
                      child: Material(
                        color: AppColors.onDark.withValues(alpha: 0.13),
                        borderRadius: BorderRadius.circular(12),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () {
                            HapticFeedback.selectionClick();
                            _showNotificationsSheet(context);
                          },
                          child: SizedBox(
                            width: 44,
                            height: 44,
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                const Icon(
                                  Icons.notifications_none_rounded,
                                  color: AppColors.onDark,
                                  size: 21,
                                ),
                                if (hasAttention)
                                  Positioned(
                                    top: 10,
                                    right: 10,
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
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: AppColors.onDark.withValues(alpha: 0.22),
                          width: 1.5,
                        ),
                      ),
                      child: CircleAvatar(
                        radius: 25,
                        backgroundColor: AppColors.primary,
                        child: Text(
                          resident?.initials ?? 'KA',
                          style: AppText.appBar.copyWith(color: AppColors.onDark),
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            greetingForHour(DateTime.now().hour),
                            style: AppText.caption.copyWith(
                              color: AppColors.onDarkSubtle,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            resident?.fullName ?? user?.name ?? 'Verified Resident',
                            maxLines: 2,
                            softWrap: true,
                            style: AppText.pageTitle.copyWith(
                              color: AppColors.onDark,
                              height: 1.18,
                            ),
                          ),
                          const SizedBox(height: 5),
                          Row(
                            children: [
                              const Icon(
                                Icons.verified_rounded,
                                size: 14,
                                color: Color(0xFF6EE7B7),
                              ),
                              const SizedBox(width: 5),
                              Expanded(
                                child: Text(
                                  '${resident?.residentCode ?? 'RES-VERIFIED'} · ${(resident?.isVoter ?? false) ? 'Verified Voter' : 'Verified Resident'}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppText.caption.copyWith(
                                    color: AppColors.onDarkSubtle,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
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
                  ],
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
                if ((dash?.advisories.isNotEmpty ?? false) || (dash?.civicSafety?.suspensionDetected ?? false)) ...[
                  CivicAlertHighlightCard(
                    advisories: dash?.advisories ?? const [],
                    safety: dash?.civicSafety,
                    onTap: () => showCivicSafetyAlertSheet(context, controller),
                  ),
                  const SizedBox(height: 16),
                ],
                const Text('Quick Barangay Services', style: AppText.section),
                const SizedBox(height: 12),

                // Compact 2x2 Quick Services Grid (tighter height brings Active Request & Safety Monitor higher)
                GridView.count(
                  padding: EdgeInsets.zero,
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  childAspectRatio: 1.44,
                  children: [
                    _QuickTile(
                      icon: Icons.description_outlined,
                      title: 'Certificates',
                      subtitle: 'Clearance & IDs',
                      onTap: () => onNavigateTab(1),
                    ),
                    _QuickTile(
                      icon: Icons.schedule_rounded,
                      iconBg: hasAwaitingPayment ? AppColors.amberSoft : AppColors.infoSoft,
                      iconColor: hasAwaitingPayment ? AppColors.amberDark : AppColors.info,
                      badgeCount: activeCount,
                      badgeUrgent: hasAwaitingPayment,
                      title: 'Track Status',
                      subtitle: activeCount > 0
                          ? '$activeCount active request${activeCount == 1 ? '' : 's'}'
                          : 'View history',
                      onTap: () => onNavigateTab(2),
                    ),
                    _QuickTile(
                      icon: Icons.gpp_maybe_outlined,
                      iconBg: AppColors.dangerSoft,
                      iconColor: AppColors.danger,
                      title: 'Report Issue',
                      subtitle: 'Online Sumbong',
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
                      iconBg: AppColors.surfaceMuted,
                      iconColor: AppColors.deepForest,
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

                const SizedBox(height: 18),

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
                        minimumSize: const Size(48, 40),
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      ),
                      child: Text(
                        'View all →',
                        style: AppText.fieldLabel.copyWith(color: AppColors.primary),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),

                if (isInitialLoading)
                  const _HomeLoadingPlaceholderCard()
                else if (activeReq != null)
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

                // Live Civic Safety & Barangay Advisory Card (60% clean neutral surface)
                if (isInitialLoading)
                  const _HomeLoadingPlaceholderCard(compact: true)
                else
                  CivicSafetySummaryCard(
                    safety: dash?.civicSafety,
                    advisories: dash?.advisories ?? const [],
                    totalResidents: dash?.totalResidents ?? 0,
                    totalHouseholds: dash?.totalHouseholds ?? 0,
                    onTap: () => showCivicSafetyAlertSheet(context, controller),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

}

/// Returns a natural Filipino greeting based on local hour (0-23).
String greetingForHour(int hour) {
  if (hour >= 5 && hour < 12) return 'Magandang umaga,';
  if (hour == 12) return 'Magandang tanghali,';
  if (hour >= 13 && hour < 18) return 'Magandang hapon,';
  return 'Magandang gabi,';
}

class _QuickTile extends StatelessWidget {
  const _QuickTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.iconBg = AppColors.primarySoft,
    this.iconColor = AppColors.primary,
    this.badgeCount = 0,
    this.badgeUrgent = false,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final Color iconBg;
  final Color iconColor;
  final int badgeCount;
  final bool badgeUrgent;

  @override
  Widget build(BuildContext context) {
    return FigmaCard(
      padding: const EdgeInsets.fromLTRB(13, 12, 13, 12),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: iconBg,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(icon, color: iconColor, size: 20),
              ),
              const Spacer(),
              if (badgeCount > 0)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: badgeUrgent ? AppColors.amberSoft : AppColors.primarySoft,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '$badgeCount',
                    style: AppText.badge.copyWith(
                      color: badgeUrgent ? AppColors.amberDark : AppColors.primary,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                )
              else
                const Icon(Icons.chevron_right_rounded, color: AppColors.hint, size: 18),
            ],
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.cardTitle.copyWith(fontSize: 14.5),
              ),
              const SizedBox(height: 1),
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

class _HomeLoadingPlaceholderCard extends StatelessWidget {
  const _HomeLoadingPlaceholderCard({this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    return FigmaCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 140,
            height: 12,
            decoration: BoxDecoration(
              color: AppColors.surfaceMuted,
              borderRadius: BorderRadius.circular(6),
            ),
          ),
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            height: 14,
            decoration: BoxDecoration(
              color: AppColors.surfaceMuted,
              borderRadius: BorderRadius.circular(7),
            ),
          ),
          if (!compact) ...[
            const SizedBox(height: 8),
            Container(
              width: 210,
              height: 12,
              decoration: BoxDecoration(
                color: AppColors.surfaceMuted,
                borderRadius: BorderRadius.circular(6),
              ),
            ),
          ],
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

    final step1Label = request.isBlotter ? 'Filed' : 'Submitted';
    final step2Label = request.isBlotter
        ? 'Recorded'
        : (needsPay ? 'Payment' : 'Review');
    final step3Label = request.isBlotter
        ? 'Settled'
        : (request.isReleased ? 'Claimed' : 'Ready');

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
                const SizedBox(height: 14),
                _MiniRequestStepper(
                  step: request.progressStep,
                  accent: footerFg,
                  labels: [step1Label, step2Label, step3Label],
                  declined: request.status == 'Declined',
                  finalPending: request.isForPickup || request.hasActiveBlotter,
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

class _MiniRequestStepper extends StatelessWidget {
  const _MiniRequestStepper({
    required this.step,
    required this.accent,
    required this.labels,
    this.declined = false,
    this.finalPending = false,
  });

  final int step;
  final Color accent;
  final List<String> labels;
  final bool declined;
  final bool finalPending;

  @override
  Widget build(BuildContext context) {
    Widget dot(int index) {
      final completed = !declined && (step > index || (index == 3 && step >= 3 && !finalPending));
      final current = !declined && step == index && !completed;
      final isDeclinedEnd = declined && index == 3;
      final dotColor = isDeclinedEnd
          ? AppColors.danger
          : (completed || current ? accent : AppColors.surfaceMuted);

      return Container(
        width: 20,
        height: 20,
        decoration: BoxDecoration(
          color: completed || isDeclinedEnd ? dotColor : AppColors.surface,
          shape: BoxShape.circle,
          border: Border.all(
            color: completed || current || isDeclinedEnd ? dotColor : AppColors.borderStrong,
            width: current ? 2.2 : 1.5,
          ),
        ),
        child: completed
            ? const Icon(Icons.check_rounded, size: 12, color: AppColors.onDark)
            : (current
                ? Center(
                    child: Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(color: accent, shape: BoxShape.circle),
                    ),
                  )
                : null),
      );
    }

    Widget connector(bool filled) {
      return Expanded(
        child: Container(
          height: 2,
          margin: const EdgeInsets.symmetric(horizontal: 4),
          color: filled ? accent : AppColors.border,
        ),
      );
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(
            children: [
              dot(1),
              connector(!declined && step >= 2),
              dot(2),
              connector(!declined && step >= 3),
              dot(3),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              child: Text(
                labels[0],
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.start,
                style: AppText.badge.copyWith(
                  fontSize: 10.5,
                  color: step >= 1 ? AppColors.ink : AppColors.muted,
                  fontWeight: step == 1 ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ),
            Expanded(
              child: Text(
                labels[1],
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: AppText.badge.copyWith(
                  fontSize: 10.5,
                  color: !declined && step >= 2 ? AppColors.ink : AppColors.muted,
                  fontWeight: !declined && step == 2 ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ),
            Expanded(
              child: Text(
                declined ? 'Declined' : labels[2],
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.end,
                style: AppText.badge.copyWith(
                  fontSize: 10.5,
                  color: declined
                      ? AppColors.danger
                      : (step >= 3 ? AppColors.ink : AppColors.muted),
                  fontWeight: step >= 3 || declined ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
