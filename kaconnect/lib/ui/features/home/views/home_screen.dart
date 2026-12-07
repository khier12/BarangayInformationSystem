import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../data/models/models.dart';
import '../../../../data/repositories/app_controller.dart';
import '../../../../data/services/push_notification_service.dart';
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
      onRefresh: () => refreshDataAndCheckUpdates(context, controller),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.zero,
        children: [
          // Clean Deep Forest Resident Greeting Hero Header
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
                    Semantics(
                      button: true,
                      label: hasAttention ? 'Recent updates, new items available' : 'Recent updates',
                      child: Material(
                        color: AppColors.onDark.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(13),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(13),
                          onTap: () {
                            HapticFeedback.selectionClick();
                            _showNotificationsSheet(context);
                          },
                          child: SizedBox(
                            width: 48,
                            height: 48,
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
                                    top: 11,
                                    right: 11,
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
                          const SizedBox(height: 4),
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
                  _CivicAlertHighlightCard(
                    advisories: dash?.advisories ?? const [],
                    safety: dash?.civicSafety,
                    onTap: () => showCivicSafetyAlertSheet(context, controller),
                  ),
                  const SizedBox(height: 16),
                ],
                const Text('Quick Barangay Services', style: AppText.section),
                const SizedBox(height: 12),

                // 2x2 Quick Services Grid
                GridView.count(
                  padding: EdgeInsets.zero,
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

                // Live Civic Safety & Barangay Advisory Card (60% clean neutral surface)
                _CivicSafetySummaryCard(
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

/// Opens the live Civic Safety, Official Advisories & #WalangPasok detail modal.
///
/// When triggered from a tapped push notification, passes [incomingAlert] so the
/// resident immediately sees the exact alert headline and message even before
/// background refresh completes, alongside live environmental sensors and hotlines.
void showCivicSafetyAlertSheet(
  BuildContext context,
  AppController controller, {
  PushTapEvent? incomingAlert,
}) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    builder: (ctx) => ListenableBuilder(
      listenable: controller,
      builder: (_, _) {
        final dash = controller.dashboard;
        final safety = dash?.civicSafety;
        final rawAdvisories = dash?.advisories ?? const <BarangayAdvisoryModel>[];
        final tanodPhone = dash?.tanodPhone ?? '(049) 545-8120';

        // Prioritize the tapped advisory if it exists in the live list.
        final matchedAdvisory = incomingAlert?.advisoryId != null
            ? rawAdvisories
                .cast<BarangayAdvisoryModel?>()
                .firstWhere((a) => a?.id == incomingAlert!.advisoryId, orElse: () => null)
            : null;
        final advisories = matchedAdvisory != null
            ? [matchedAdvisory, ...rawAdvisories.where((a) => a.id != matchedAdvisory.id)]
            : rawAdvisories;

        final showIncomingBanner = incomingAlert != null &&
            matchedAdvisory == null &&
            (incomingAlert.title.isNotEmpty || incomingAlert.body.isNotEmpty);
        final incomingSeverity = incomingAlert?.severity ?? (incomingAlert?.urgent == true ? 'danger' : 'info');
        final (incomingBg, incomingBorder, incomingFg) = _colorsForSeverity(incomingSeverity);

        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: incomingAlert != null ? 0.82 : 0.78,
          maxChildSize: 0.94,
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
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Civic Safety & Advisories', style: AppText.appBar),
                        const SizedBox(height: 2),
                        Text(
                          safety?.location ?? 'Barangay Kay-Anlog, Calamba City',
                          style: AppText.caption,
                        ),
                      ],
                    ),
                  ),
                  StatusBadge(
                    label: safety?.overallLabel ?? 'Live Monitor',
                    tone: _toneForSafetyLevel(safety?.overallLevel ?? 'ok'),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              if (showIncomingBanner) ...[
                Container(
                  padding: const EdgeInsets.all(15),
                  decoration: BoxDecoration(
                    color: incomingBg,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: incomingBorder, width: 1.4),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          StatusBadge(
                            label: incomingAlert.urgent ? 'Urgent Alert' : 'Barangay Alert',
                            tone: _toneForSafetyLevel(incomingSeverity),
                          ),
                          const StatusBadge(
                            label: 'Live Push',
                            tone: StatusTone.success,
                          ),
                        ],
                      ),
                      const SizedBox(height: 9),
                      Text(
                        incomingAlert.title,
                        style: AppText.section.copyWith(color: AppColors.ink),
                      ),
                      if (incomingAlert.body.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          incomingAlert.body,
                          style: AppText.body.copyWith(color: AppColors.ink, height: 1.45),
                        ),
                      ],
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Icon(Icons.verified_user_outlined, size: 15, color: incomingFg),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              'Barangay Kay-Anlog Automated Safety Monitor · Calamba City',
                              style: AppText.caption.copyWith(color: incomingFg, fontWeight: FontWeight.w600),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
              ],

              if (advisories.isNotEmpty) ...[
                const Text('Official Barangay Advisories', style: AppText.section),
                const SizedBox(height: 10),
                ...advisories.map(
                  (adv) {
                    final (bg, border, fg) = _colorsForSeverity(adv.severity);
                    final isHighlighted = matchedAdvisory?.id == adv.id;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: bg,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: border, width: isHighlighted ? 1.6 : 1),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                StatusBadge(
                                  label: adv.severityLabel,
                                  tone: _toneForSafetyLevel(adv.severity),
                                ),
                                if (adv.isAutoSuggested)
                                  const StatusBadge(
                                    label: 'Auto-Detected',
                                    tone: StatusTone.success,
                                  ),
                                Text(
                                  adv.categoryLabel,
                                  style: AppText.badge.copyWith(color: fg),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(adv.title, style: AppText.cardTitle),
                            const SizedBox(height: 4),
                            Text(adv.message, style: AppText.body),
                            if ((adv.affectedScope ?? '').isNotEmpty || (adv.sourceLabel ?? '').isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Text(
                                [
                                  if ((adv.affectedScope ?? '').isNotEmpty) 'Scope: ${adv.affectedScope}',
                                  if ((adv.sourceLabel ?? '').isNotEmpty) 'Source: ${adv.sourceLabel}',
                                ].join(' · '),
                                style: AppText.caption,
                              ),
                            ],
                          ],
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 6),
              ],

              if (safety != null && safety.live) ...[
                const Text('Live Environmental Sensors', style: AppText.section),
                const SizedBox(height: 10),
                FigmaCard(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.info_outline_rounded, color: AppColors.primary, size: 20),
                          const SizedBox(width: 8),
                          const Expanded(
                            child: Text('Weather & PAGASA Heat Index', style: AppText.cardTitle),
                          ),
                          StatusBadge(
                            label: safety.heatCategory,
                            tone: _toneForSafetyLevel(safety.weatherLevel),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      if (safety.weatherAvailable) ...[
                        Text(
                          '${safety.conditionLabel} · ${safety.temperatureC?.toStringAsFixed(1) ?? '-'}°C (Feels like ${safety.heatIndexC?.toStringAsFixed(1) ?? '-'}°C, Peak ${safety.peakHeatIndexC?.toStringAsFixed(1) ?? '-'}°C)',
                          style: AppText.body,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Rain chance: ${safety.rainProbabilityPct}% · Rainfall: ${safety.rainMm.toStringAsFixed(1)} mm · Wind gusts: ${safety.windGustsKmh.toStringAsFixed(1)} km/h',
                          style: AppText.caption,
                        ),
                        if (safety.heatGuidance.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Text(safety.heatGuidance, style: AppText.caption),
                        ],
                      ] else
                        const Text('Weather sensor temporarily unavailable.', style: AppText.caption),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                FigmaCard(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.shield_outlined, color: AppColors.primary, size: 20),
                          const SizedBox(width: 8),
                          const Expanded(
                            child: Text('Taal Vog & Air Quality', style: AppText.cardTitle),
                          ),
                          StatusBadge(
                            label: safety.airCategory,
                            tone: _toneForSafetyLevel(safety.airLevel),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      if (safety.airAvailable) ...[
                        Text(
                          'US AQI ${safety.usAqi ?? 0} · PM2.5 ${safety.pm25?.toStringAsFixed(1) ?? '-'} · PM10 ${safety.pm10?.toStringAsFixed(1) ?? '-'} · SO₂ ${safety.so2?.toStringAsFixed(1) ?? '-'} µg/m³',
                          style: AppText.body,
                        ),
                        if (safety.airGuidance.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(safety.airGuidance, style: AppText.caption),
                        ],
                      ] else
                        const Text('Air quality feed temporarily unavailable.', style: AppText.caption),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                FigmaCard(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.gpp_maybe_outlined, color: AppColors.primary, size: 20),
                          const SizedBox(width: 8),
                          const Expanded(
                            child: Text('Nearby Seismic Monitor (USGS)', style: AppText.cardTitle),
                          ),
                          StatusBadge(
                            label: safety.earthquakes.isEmpty ? 'Quiet' : '${safety.earthquakes.length} logged',
                            tone: _toneForSafetyLevel(safety.quakesLevel),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      if (safety.earthquakes.isEmpty)
                        const Text('No M2.5+ earthquakes detected within 180 km in the past 14 days.', style: AppText.caption)
                      else
                        ...safety.earthquakes.map(
                          (eq) => Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: Text(
                              'M${eq.magnitude.toStringAsFixed(1)} · ${eq.place}${eq.distanceKm != null ? ' (${eq.distanceKm} km away)' : ''} · ${eq.occurredHuman}',
                              style: AppText.caption,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                if (safety.suspensionNews.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  FigmaCard(
                    borderColor: AppColors.amber,
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Row(
                          children: [
                            Icon(Icons.volume_up_outlined, color: AppColors.amberDark, size: 20),
                            SizedBox(width: 8),
                            Expanded(child: Text('Detected Walang Pasok News', style: AppText.cardTitle)),
                          ],
                        ),
                        const SizedBox(height: 8),
                        ...safety.suspensionNews.map(
                          (item) => Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: Text(
                              '• ${item.title} (${item.source} · ${item.publishedHuman})',
                              style: AppText.caption,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 16),
              ],

              OutlinedButton.icon(
                onPressed: () {
                  final digits = tanodPhone.replaceAll(RegExp(r'[^0-9+]'), '');
                  launchUrl(Uri.parse('tel:$digits'));
                },
                icon: const Icon(Icons.phone_in_talk_rounded, color: AppColors.primary),
                label: Text('Call 24/7 Barangay Tanod ($tanodPhone)'),
              ),
            ],
          ),
        );
      },
    ),
  );
}

StatusTone _toneForSafetyLevel(String level) {
  return switch (level.toLowerCase()) {
    'danger' => StatusTone.danger,
    'warning' => StatusTone.warning,
    'info' => StatusTone.info,
    _ => StatusTone.success,
  };
}

(Color, Color, Color) _colorsForSeverity(String severity) {
  return switch (severity.toLowerCase()) {
    'danger' => (AppColors.dangerSoft, AppColors.dangerBorder, AppColors.danger),
    'warning' => (AppColors.amberSoft, AppColors.amber, AppColors.amberDark),
    _ => (AppColors.infoSoft, AppColors.border, AppColors.info),
  };
}

class _CivicAlertHighlightCard extends StatelessWidget {
  const _CivicAlertHighlightCard({
    required this.advisories,
    required this.safety,
    required this.onTap,
  });

  final List<BarangayAdvisoryModel> advisories;
  final CivicSafetyModel? safety;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final top = advisories.isNotEmpty ? advisories.first : null;
    final severity = top?.severity ?? 'warning';
    final (bg, border, fg) = _colorsForSeverity(severity);
    final title = top?.title ??
        (safety?.suspensionNews.isNotEmpty == true
            ? safety!.suspensionNews.first.title
            : 'Calamba / Laguna Suspension Watch');
    final subtitle = top?.message ?? 'Possible local class suspension report detected. Tap to inspect details.';
    final badgeText = top?.severityLabel ?? 'Walang Pasok Watch';

    return FigmaCard(
      color: bg,
      borderColor: border,
      borderWidth: 1.3,
      padding: const EdgeInsets.all(14),
      onTap: onTap,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(11),
              border: Border.all(color: border),
            ),
            child: Icon(Icons.volume_up_outlined, color: fg, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    StatusBadge(label: badgeText, tone: _toneForSafetyLevel(severity)),
                    if (top?.isAutoSuggested == true)
                      const StatusBadge(
                        label: 'Auto-Detected',
                        tone: StatusTone.success,
                      ),
                    if (advisories.length > 1)
                      Text('+${advisories.length - 1} more', style: AppText.badge.copyWith(color: fg)),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.cardTitle,
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.caption.copyWith(color: AppColors.ink),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          Icon(Icons.chevron_right_rounded, color: fg, size: 20),
        ],
      ),
    );
  }
}

class _CivicSafetySummaryCard extends StatelessWidget {
  const _CivicSafetySummaryCard({
    required this.safety,
    required this.advisories,
    required this.totalResidents,
    required this.totalHouseholds,
    required this.onTap,
  });

  final CivicSafetyModel? safety;
  final List<BarangayAdvisoryModel> advisories;
  final int totalResidents;
  final int totalHouseholds;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final hasLive = safety != null && safety!.live;

    return FigmaCard(
      padding: const EdgeInsets.all(16),
      onTap: hasLive || advisories.isNotEmpty ? onTap : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: AppColors.primarySoft,
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(
                  hasLive ? Icons.shield_outlined : Icons.verified_rounded,
                  color: AppColors.primary,
                  size: 16,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  hasLive ? 'KAY-ANLOG LIVE SAFETY MONITOR' : 'BARANGAY KAY-ANLOG ADVISORY',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.overline,
                ),
              ),
              if (hasLive)
                const Icon(Icons.chevron_right_rounded, color: AppColors.hint, size: 19),
            ],
          ),
          const SizedBox(height: 10),
          if (hasLive) ...[
            Text(safety!.overallLabel, style: AppText.cardTitle),
            const SizedBox(height: 4),
            Text(
              'Tap for live PAGASA heat index, Taal Vog air quality, USGS quakes & auto-detected advisories.',
              style: AppText.caption,
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (safety!.weatherAvailable && safety!.heatIndexC != null)
                  _StatPill(
                    icon: Icons.info_outline_rounded,
                    label: '${safety!.heatIndexC!.toStringAsFixed(0)}°C · ${safety!.heatCategory}',
                  ),
                if (safety!.airAvailable && safety!.usAqi != null)
                  _StatPill(
                    icon: Icons.shield_outlined,
                    label: 'AQI ${safety!.usAqi} · ${safety!.airCategory.split('·').first.trim()}',
                  ),
                if (safety!.quakesAvailable)
                  _StatPill(
                    icon: Icons.gpp_maybe_outlined,
                    label: safety!.latestQuake != null
                        ? 'M${safety!.latestQuake!.magnitude.toStringAsFixed(1)} nearby'
                        : 'No recent quakes',
                  ),
              ],
            ),
          ] else ...[
            const Text(
              'Barangay Kay-Anlog Online E-Services Active',
              style: AppText.cardTitle,
            ),
            const SizedBox(height: 4),
            const Text(
              'Present your Digital Resident ID QR at Window 2 for priority certificate claiming.',
              style: AppText.caption,
            ),
            if (totalResidents > 0 || totalHouseholds > 0) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _StatPill(
                    icon: Icons.person_outline_rounded,
                    label: '$totalResidents Residents',
                  ),
                  _StatPill(
                    icon: Icons.home_work_outlined,
                    label: '$totalHouseholds Households',
                  ),
                ],
              ),
            ],
          ],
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
        color: AppColors.canvas,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppColors.border),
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
