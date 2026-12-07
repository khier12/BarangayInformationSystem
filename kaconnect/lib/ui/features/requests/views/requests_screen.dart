import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../data/models/models.dart';
import '../../../../data/repositories/app_controller.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../services/views/request_certificate_screen.dart';

class RequestsScreen extends StatefulWidget {
  const RequestsScreen({
    super.key,
    required this.controller,
    required this.onBackToHome,
    required this.onGoToRequests,
  });

  final AppController controller;
  final VoidCallback onBackToHome;
  final VoidCallback onGoToRequests;

  @override
  State<RequestsScreen> createState() => _RequestsScreenState();
}

class _RequestsScreenState extends State<RequestsScreen> {
  String _filter = 'All';

  void _openRequestDetail(ServiceRequestModel request) {
    showRequestDetailSheet(context, widget.controller, request);
  }

  void _openNewRequest() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => RequestCertificateScreen(
          controller: widget.controller,
          onGoToRequests: widget.onGoToRequests,
          onGoToHome: widget.onBackToHome,
        ),
      ),
    );
  }

  IconData _incidentIcon(String category) {
    final c = category.toLowerCase();
    if (c.contains('noise')) return Icons.volume_up_outlined;
    if (c.contains('peace') || c.contains('disturbance') || c.contains('safety')) {
      return Icons.shield_outlined;
    }
    if (c.contains('road') || c.contains('light') || c.contains('infra') || c.contains('drain')) {
      return Icons.construction_outlined;
    }
    if (c.contains('waste') || c.contains('garbage') || c.contains('sanit')) {
      return Icons.delete_outline_rounded;
    }
    return Icons.report_problem_outlined;
  }

  void _openIncidentDetail(IncidentReportModel initialIncident) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => ListenableBuilder(
        listenable: widget.controller,
        builder: (_, _) {
          final incident = widget.controller.incidents
              .cast<IncidentReportModel?>()
              .firstWhere((item) => item?.id == initialIncident.id, orElse: () => initialIncident)!;

          final statusTone = StatusBadge.toneForStatus(incident.status);
          final (iconBg, iconFg) = switch (statusTone) {
            StatusTone.success => (AppColors.primarySoft, AppColors.primary),
            StatusTone.info => (AppColors.infoSoft, AppColors.info),
            StatusTone.warning => (AppColors.amberSoft, AppColors.amberDark),
            StatusTone.danger => (AppColors.dangerSoft, AppColors.danger),
            StatusTone.neutral => (AppColors.surfaceMuted, AppColors.muted),
          };
          final timeline = incident.updates.reversed.toList();

          return DraggableScrollableSheet(
            expand: false,
            initialChildSize: 0.78,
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

                // Header with Category Icon + Reference + Status Badge
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: iconBg,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(_incidentIcon(incident.category), color: iconFg, size: 22),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(incident.categoryLabel, style: AppText.appBar),
                          const SizedBox(height: 2),
                          Text(
                            'Ref #${incident.referenceNumber} · ${formatShortDate(incident.createdAt)}',
                            style: AppText.caption,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    StatusBadge(label: incident.status),
                  ],
                ),
                const SizedBox(height: 14),

                // 5-Stage Case Progress Card
                _IncidentProgressCard(
                  status: incident.status,
                  teamLabel: incident.assignedTeamLabel ?? incident.suggestedTeamLabel,
                ),
                const SizedBox(height: 14),

                // Structured Details Card with Icon Rows + Quoted Report Description
                FigmaCard(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _iconKv(Icons.location_on_outlined, 'Location', incident.location),
                      _iconKv(
                        Icons.shield_outlined,
                        'Assigned Team',
                        incident.assignedTeamLabel ?? incident.suggestedTeamLabel,
                      ),
                      _iconKv(
                        incident.keepIdentityConfidential
                            ? Icons.lock_outline_rounded
                            : Icons.verified_user_outlined,
                        'Confidentiality',
                        incident.keepIdentityConfidential ? 'Identity Hidden' : 'Standard',
                      ),
                      if (incident.hasEvidence)
                        _iconKv(
                          Icons.attach_file_rounded,
                          'Evidence',
                          incident.evidenceOriginalName ?? 'Attached',
                        ),
                      const SizedBox(height: 8),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.canvas,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('REPORTED DETAILS', style: AppText.overline),
                            const SizedBox(height: 5),
                            Text(incident.description, style: AppText.body),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                if (timeline.isNotEmpty) ...[
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      const Expanded(child: Text('Response Timeline', style: AppText.section)),
                      Text(
                        'Latest first',
                        style: AppText.badge.copyWith(color: AppColors.muted),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  FigmaCard(
                    padding: const EdgeInsets.fromLTRB(14, 16, 14, 16),
                    child: Column(
                      children: List.generate(timeline.length, (i) {
                        final u = timeline[i];
                        final isLatest = i == 0;
                        final isLast = i == timeline.length - 1;
                        return IntrinsicHeight(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              SizedBox(
                                width: 22,
                                child: Column(
                                  children: [
                                    Container(
                                      width: isLatest ? 16 : 12,
                                      height: isLatest ? 16 : 12,
                                      margin: EdgeInsets.only(top: isLatest ? 2 : 4),
                                      decoration: BoxDecoration(
                                        color: isLatest ? AppColors.primary : AppColors.primarySoft,
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: isLatest ? AppColors.primarySoft : AppColors.primaryBorder,
                                          width: isLatest ? 3 : 1.5,
                                        ),
                                      ),
                                    ),
                                    if (!isLast)
                                      Expanded(
                                        child: Container(
                                          width: 2,
                                          margin: const EdgeInsets.symmetric(vertical: 3),
                                          color: AppColors.primaryBorder,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Padding(
                                  padding: EdgeInsets.only(bottom: isLast ? 0 : 14),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              u.status,
                                              style: AppText.captionBold.copyWith(
                                                color: isLatest ? AppColors.primary : AppColors.ink,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Text(
                                            formatShortDate(u.createdAt),
                                            style: AppText.badge.copyWith(
                                              color: AppColors.hint,
                                              fontWeight: FontWeight.w500,
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        u.message,
                                        style: isLatest ? AppText.body : AppText.caption,
                                      ),
                                      if (u.author != null && u.author!.isNotEmpty) ...[
                                        const SizedBox(height: 3),
                                        Text(
                                          'By ${u.author!}',
                                          style: AppText.badge.copyWith(
                                            color: AppColors.muted,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      }),
                    ),
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final requests = widget.controller.requests;
    final incidents = widget.controller.incidents;
    final totalCount = requests.length + incidents.length;

    final inReviewCount = requests
        .where((r) => r.status == 'Pending' || r.status == 'Awaiting Payment' || r.hasActiveBlotter)
        .length;
    final forPickupCount = requests.where((r) => r.isForPickup).length;
    final releasedCount = requests
        .where((r) => r.status == 'Completed' && !r.isForPickup && !r.hasActiveBlotter)
        .length;
    final incidentCount = incidents.length;

    final filters = [
      ('All', totalCount),
      ('In Review', inReviewCount),
      ('For Pickup', forPickupCount),
      ('Released', releasedCount),
      ('Incidents', incidentCount),
    ];

    bool matchesRequestFilter(ServiceRequestModel r) {
      return switch (_filter) {
        'In Review' => r.status == 'Pending' || r.status == 'Awaiting Payment' || r.hasActiveBlotter,
        'For Pickup' => r.isForPickup,
        'Released' => r.status == 'Completed' && !r.isForPickup && !r.hasActiveBlotter,
        _ => true,
      };
    }

    // Featured top active request (prioritize actionable requests in "All")
    ServiceRequestModel? featured;
    if (_filter != 'Incidents') {
      final matchingReqs = requests.where(matchesRequestFilter).toList();
      if (matchingReqs.isNotEmpty) {
        if (_filter == 'All') {
          featured = matchingReqs.cast<ServiceRequestModel?>().firstWhere(
                (r) => r!.isAwaitingPayment,
                orElse: () => null,
              ) ??
              matchingReqs.cast<ServiceRequestModel?>().firstWhere(
                (r) => r!.isForPickup,
                orElse: () => null,
              ) ??
              matchingReqs.cast<ServiceRequestModel?>().firstWhere(
                (r) => r!.hasActiveBlotter,
                orElse: () => null,
              ) ??
              matchingReqs.cast<ServiceRequestModel?>().firstWhere(
                (r) => r!.status == 'Pending',
                orElse: () => null,
              ) ??
              matchingReqs.first;
        } else {
          featured = matchingReqs.first;
        }
      }
    }

    // Unified Recent History (requests + incidents sorted by most recent)
    final historyEntries = <_HistoryEntry>[];
    if (_filter != 'Incidents') {
      for (final r in requests) {
        if (featured != null && r.id == featured.id) continue;
        if (matchesRequestFilter(r)) {
          final (rowIconBg, rowIconColor) = switch (StatusBadge.toneForStatus(r.displayStatus)) {
            StatusTone.info => (AppColors.infoSoft, AppColors.info),
            StatusTone.warning => (AppColors.amberSoft, AppColors.amberDark),
            StatusTone.danger => (AppColors.dangerSoft, AppColors.danger),
            _ => (AppColors.primarySoft, AppColors.primary),
          };
          historyEntries.add(
            _HistoryEntry(
              title: r.title,
              subtitle: '#${r.referenceNumber} · ${formatCompactDate(r.createdAt)}',
              status: r.displayStatus,
              icon: r.isCertificate ? Icons.description_outlined : Icons.gavel_rounded,
              iconBg: rowIconBg,
              iconColor: rowIconColor,
              sortDate: r.updatedAt ?? r.createdAt ?? DateTime(2000),
              onTap: () => _openRequestDetail(r),
            ),
          );
        }
      }
    }
    if (_filter == 'All' || _filter == 'Incidents') {
      for (final inc in incidents) {
        final incResolved = inc.status == 'Resolved' || inc.status == 'Closed';
        historyEntries.add(
          _HistoryEntry(
            title: inc.categoryLabel,
            subtitle: '#${inc.referenceNumber} · ${formatCompactDate(inc.createdAt)}',
            status: inc.status,
            icon: _incidentIcon(inc.category),
            iconBg: incResolved ? AppColors.primarySoft : AppColors.dangerSoft,
            iconColor: incResolved ? AppColors.primary : AppColors.danger,
            sortDate: inc.createdAt ?? DateTime(2000),
            onTap: () => _openIncidentDetail(inc),
          ),
        );
      }
    }
    historyEntries.sort((a, b) => b.sortDate.compareTo(a.sortDate));

    return Scaffold(
      body: RefreshIndicator(
        color: AppColors.primary,
        onRefresh: () => refreshDataAndCheckUpdates(context, widget.controller),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.only(bottom: 28),
          children: [
            // Clean Rounded Deep Forest Header (30% secondary brand surface)
            BrandHeroHeader(
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'My Requests',
                          style: AppText.pageTitle.copyWith(color: AppColors.onDark),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Track your certificates, payments & reports',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.caption.copyWith(
                            color: AppColors.onDarkMuted,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Tooltip(
                    message: 'Request new certificate',
                    child: Material(
                      color: AppColors.primary,
                      borderRadius: BorderRadius.circular(13),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(13),
                        onTap: _openNewRequest,
                        child: const SizedBox(
                          width: 48,
                          height: 48,
                          child: Icon(
                            Icons.add_rounded,
                            color: AppColors.onDark,
                            size: 24,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // Single Clean Filter Row with Counts
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: filters.map((entry) {
                  final (key, count) = entry;
                  final selected = key == _filter;
                  final label = count > 0 || key == 'All' ? '$key ($count)' : key;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(label),
                      selected: selected,
                      onSelected: (_) {
                        if (!selected) {
                          HapticFeedback.selectionClick();
                          setState(() => _filter = key);
                        }
                      },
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

            if (featured != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
                child: _FeaturedStepperCard(
                  request: featured,
                  onTap: () => _openRequestDetail(featured!),
                ),
              ),

            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text('Recent Activity', style: AppText.section),
                  const SizedBox(height: 10),
                  if (historyEntries.isEmpty && featured == null)
                    FigmaCard(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        children: [
                          Icon(
                            _filter == 'All' ? Icons.assignment_outlined : Icons.filter_alt_off_outlined,
                            size: 32,
                            color: AppColors.muted,
                          ),
                          const SizedBox(height: 10),
                          Text(
                            _filter == 'All' ? 'No requests yet' : 'No "$_filter" records',
                            style: AppText.cardTitle,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _filter == 'All'
                                ? 'Submitted certificates, blotters, and incident reports appear here.'
                                : 'Switch back to All to view your other records.',
                            textAlign: TextAlign.center,
                            style: AppText.caption,
                          ),
                          if (_filter != 'All') ...[
                            const SizedBox(height: 14),
                            OutlinedButton(
                              onPressed: () => setState(() => _filter = 'All'),
                              child: const Text('Show All'),
                            ),
                          ] else ...[
                            const SizedBox(height: 14),
                            FilledButton(
                              onPressed: _openNewRequest,
                              child: const Text('Request a Certificate'),
                            ),
                          ],
                        ],
                      ),
                    )
                  else if (historyEntries.isEmpty)
                    const Padding(
                      padding: EdgeInsets.only(bottom: 10),
                      child: Text(
                        'No older requests in this filter.',
                        style: AppText.caption,
                      ),
                    )
                  else
                    ...historyEntries.map(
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
                                child: Icon(item.icon, color: item.iconColor, size: 20),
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
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppText.caption,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              StatusBadge(label: item.status),
                              const SizedBox(width: 4),
                              const Icon(Icons.chevron_right_rounded, color: AppColors.hint, size: 19),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HistoryEntry {
  const _HistoryEntry({
    required this.title,
    required this.subtitle,
    required this.status,
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.sortDate,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final String status;
  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final DateTime sortDate;
  final VoidCallback onTap;
}

class _FeaturedStepperCard extends StatelessWidget {
  const _FeaturedStepperCard({required this.request, required this.onTap});

  final ServiceRequestModel request;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final step = request.progressStep;
    final needsPay = request.isAwaitingPayment;
    final (footerBg, footerFg) = needsPay
        ? (AppColors.amberSoft, AppColors.amberDark)
        : (request.isForPickup
            ? (AppColors.infoSoft, AppColors.info)
            : (request.status == 'Declined'
                ? (AppColors.dangerSoft, AppColors.danger)
                : (AppColors.primarySoft, AppColors.primary)));
    final actionText = request.isBlotter
        ? (request.blotter?.hearingAt != null && request.hasActiveBlotter
            ? 'Mediation: ${formatCompactDate(request.blotter!.hearingAt)} · View updates'
            : (request.blotter != null
                ? 'Case #${request.blotter!.id} · ${request.blotter!.statusLabel}'
                : (request.status == 'Declined'
                    ? 'Declined by barangay staff · Read note'
                    : 'Waiting for barangay staff review · View details')))
        : (needsPay
            ? 'Settle fee (${request.feeLabel}) & view QR Pass'
            : (request.certificateReleased
                ? 'Claimed at Window 2 · View receipt'
                : (request.isForPickup && request.certificateControlNumber != null
                    ? 'Ready at Window 2 · View QR Pass (#${request.certificateControlNumber!})'
                    : (request.certificateControlNumber != null
                        ? 'View Digital QR Pass (#${request.certificateControlNumber!})'
                        : 'View Digital QR Pass & timeline'))));

    return FigmaCard(
      borderColor: AppColors.primaryBorder,
      borderWidth: 1.35,
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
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
                        style: AppText.section,
                      ),
                    ),
                    const SizedBox(width: 8),
                    StatusBadge(label: request.displayStatus),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  'Ref #${request.referenceNumber} · ${formatCompactDate(request.createdAt)}',
                  style: AppText.caption,
                ),
                const SizedBox(height: 16),
                _ProgressStepper(
                  step: step,
                  middleLabel: request.isBlotter
                      ? (request.blotter != null
                          ? (request.blotter!.hearingAt != null ? 'Scheduled' : 'Mediation')
                          : 'Review')
                      : (needsPay ? 'Payment' : 'Review'),
                  readyLabel: request.isBlotter
                      ? (request.status == 'Declined'
                          ? 'Declined'
                          : (request.blotter?.status == 'Settled'
                              ? 'Settled'
                              : (request.blotter?.status == 'Dismissed' ? 'Dismissed' : 'Resolved')))
                      : (request.status == 'Completed'
                          ? (request.certificateReleased
                              ? 'Released'
                              : (request.isForPickup ? 'For Pickup' : 'Issued'))
                          : (request.status == 'Declined' ? 'Declined' : 'Pickup')),
                  declined: request.status == 'Declined' || request.blotter?.status == 'Dismissed',
                  finalPending: request.isForPickup,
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
                    actionText,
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

/// Clean connected 3-step visual progress indicator.
class _ProgressStepper extends StatelessWidget {
  const _ProgressStepper({
    required this.step,
    this.middleLabel = 'Review',
    this.readyLabel = 'Ready',
    this.declined = false,
    this.finalPending = false,
  });

  final int step;
  final String middleLabel;
  final String readyLabel;
  final bool declined;
  final bool finalPending;

  @override
  Widget build(BuildContext context) {
    Widget node(int index, String label) {
      final isDeclinedNode = declined && index == 3;
      final completed = !declined && (step > index || (index == 3 && step >= 3 && !finalPending));
      final current = !declined && step == index && !completed;
      final active = completed || current || (declined && index == 1);

      return Column(
        children: [
          Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              color: isDeclinedNode
                  ? AppColors.danger
                  : (completed
                      ? AppColors.primary
                      : (current ? AppColors.primarySoft : AppColors.surfaceMuted)),
              shape: BoxShape.circle,
              border: Border.all(
                color: isDeclinedNode
                    ? AppColors.danger
                    : (active ? AppColors.primary : AppColors.border),
                width: current ? 1.8 : 1.2,
              ),
            ),
            child: Center(
              child: isDeclinedNode
                  ? const Icon(Icons.close_rounded, size: 14, color: AppColors.onDark)
                  : (completed
                      ? const Icon(Icons.check_rounded, size: 14, color: AppColors.onDark)
                      : Text(
                          '$index',
                          style: AppText.badge.copyWith(
                            color: active ? AppColors.primary : AppColors.muted,
                          ),
                        )),
            ),
          ),
          const SizedBox(height: 5),
          Text(
            label,
            textAlign: TextAlign.center,
            style: AppText.badge.copyWith(
              color: isDeclinedNode
                  ? AppColors.danger
                  : (active ? AppColors.ink : AppColors.muted),
              fontWeight: active || isDeclinedNode ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ],
      );
    }

    Widget connector(bool filled) {
      return Expanded(
        child: Padding(
          padding: const EdgeInsets.only(bottom: 18),
          child: Container(
            height: 2.5,
            decoration: BoxDecoration(
              color: filled ? AppColors.primary : AppColors.surfaceMuted,
              borderRadius: BorderRadius.circular(99),
            ),
          ),
        ),
      );
    }

    return Row(
      children: [
        node(1, 'Submitted'),
        connector(!declined && step >= 2),
        node(2, middleLabel),
        connector(!declined && step >= 3),
        node(3, readyLabel),
      ],
    );
  }
}

Widget _kv(String k, String v) {
  return Padding(
    padding: const EdgeInsets.only(bottom: 7),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(k, style: AppText.caption),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            v,
            textAlign: TextAlign.right,
            style: AppText.captionBold,
          ),
        ),
      ],
    ),
  );
}

Widget _iconKv(IconData icon, String k, String v) {
  return Padding(
    padding: const EdgeInsets.only(bottom: 9),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 1),
          child: Icon(icon, size: 16, color: AppColors.primary),
        ),
        const SizedBox(width: 8),
        Text(k, style: AppText.caption),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            v,
            textAlign: TextAlign.right,
            style: AppText.captionBold,
          ),
        ),
      ],
    ),
  );
}

class _IncidentProgressCard extends StatelessWidget {
  const _IncidentProgressCard({
    required this.status,
    required this.teamLabel,
  });

  final String status;
  final String teamLabel;

  static const _stages = ['Submitted', 'Assigned', 'Responding', 'Resolved', 'Closed'];

  int get _currentStageIndex {
    final idx = _stages.indexWhere((s) => s.toLowerCase() == status.toLowerCase());
    return idx >= 0 ? idx : 0;
  }

  String get _summaryCopy {
    return switch (status.toLowerCase()) {
      'submitted' => 'Received by Barangay Kay-Anlog and awaiting team assignment.',
      'assigned' => 'Assigned to $teamLabel for action.',
      'responding' => '$teamLabel is currently responding to your report.',
      'resolved' => 'Marked resolved by $teamLabel.',
      'closed' => 'Case resolved and officially closed.',
      _ => 'Handled by $teamLabel.',
    };
  }

  @override
  Widget build(BuildContext context) {
    final activeIndex = _currentStageIndex;
    final isDone = activeIndex >= 3;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDone ? AppColors.primarySoft : AppColors.canvas,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isDone ? AppColors.primaryBorder : AppColors.border,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: List.generate(_stages.length, (i) {
              final filled = i <= activeIndex;
              return Expanded(
                child: Padding(
                  padding: EdgeInsets.only(right: i == _stages.length - 1 ? 0 : 5),
                  child: Container(
                    height: 5,
                    decoration: BoxDecoration(
                      color: filled ? AppColors.primary : AppColors.border,
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                ),
              );
            }),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Icon(
                isDone ? Icons.check_circle_rounded : Icons.schedule_rounded,
                size: 16,
                color: AppColors.primary,
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  _summaryCopy,
                  style: AppText.captionBold.copyWith(
                    color: isDone ? AppColors.primaryDark : AppColors.ink,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

Future<void> showRequestDetailSheet(
  BuildContext context,
  AppController controller,
  ServiceRequestModel initialRequest,
) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    builder: (_) => _RequestDetailSheet(
      controller: controller,
      initialRequest: initialRequest,
    ),
  );
}

class _RequestDetailSheet extends StatefulWidget {
  const _RequestDetailSheet({
    required this.controller,
    required this.initialRequest,
  });

  final AppController controller;
  final ServiceRequestModel initialRequest;

  @override
  State<_RequestDetailSheet> createState() => _RequestDetailSheetState();
}

class _RequestDetailSheetState extends State<_RequestDetailSheet> with WidgetsBindingObserver {
  late ServiceRequestModel _current;
  bool _loadingPayment = false;
  bool _awaitingOnlineReturn = false;
  bool _polling = false;
  bool _isForeground = true;
  Timer? _liveTimer;

  bool get _needsLiveSync =>
      _current.status == 'Pending' ||
      _current.status == 'Awaiting Payment' ||
      _current.isForPickup ||
      _current.hasActiveBlotter;

  @override
  void initState() {
    super.initState();
    _current = widget.initialRequest;
    WidgetsBinding.instance.addObserver(this);
    widget.controller.addListener(_onControllerUpdated);
    _syncPollingTimer();
    if (_needsLiveSync) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          unawaited(_pollLiveUpdate());
        }
      });
    }
  }

  @override
  void dispose() {
    _liveTimer?.cancel();
    widget.controller.removeListener(_onControllerUpdated);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _onControllerUpdated() {
    if (!mounted) return;
    final latest = widget.controller.requests
        .cast<ServiceRequestModel?>()
        .firstWhere((item) => item?.id == _current.id, orElse: () => null);
    if (latest == null) return;

    final changed = latest.status != _current.status ||
        latest.responseNote != _current.responseNote ||
        latest.certificateControlNumber != _current.certificateControlNumber ||
        latest.certificateReleased != _current.certificateReleased ||
        latest.blotter?.status != _current.blotter?.status ||
        latest.blotter?.hearingAt != _current.blotter?.hearingAt ||
        latest.blotter?.updates.length != _current.blotter?.updates.length ||
        latest.latestPayment?.status != _current.latestPayment?.status ||
        latest.latestPayment?.provider != _current.latestPayment?.provider ||
        latest.latestPayment?.receiptNumber != _current.latestPayment?.receiptNumber;
    if (!changed) return;

    final prevStatus = _current.status;
    final prevReleased = _current.certificateReleased;
    final prevBlotterStatus = _current.blotter?.status;
    setState(() => _current = latest);
    _syncPollingTimer();

    if (!prevReleased && latest.certificateReleased) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Your certificate has been marked as claimed at Window 2.')),
      );
      return;
    }

    if (latest.blotter != null && prevBlotterStatus != latest.blotter!.status) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Blotter Case #${latest.blotter!.id} updated: ${latest.blotter!.statusLabel}.')),
      );
      return;
    }

    if (prevStatus != latest.status) {
      final msg = switch (latest.status) {
        'Awaiting Payment' => 'Request approved! You can now settle the fee below.',
        'Completed' => latest.isCertificate
            ? 'Payment confirmed! Your certificate has been issued.'
            : 'Your blotter request has been recorded.',
        'Declined' => 'This request was declined by barangay staff.',
        _ => null,
      };
      if (msg != null) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
      }
    }
  }

  void _syncPollingTimer() {
    if (_needsLiveSync) {
      _liveTimer ??= Timer.periodic(
        const Duration(seconds: 5),
        (_) => _pollLiveUpdate(),
      );
    } else {
      _liveTimer?.cancel();
      _liveTimer = null;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _isForeground = state == AppLifecycleState.resumed;
    if (state == AppLifecycleState.resumed && !_loadingPayment && _needsLiveSync) {
      if (_awaitingOnlineReturn &&
          (_current.latestPayment?.isOnline ?? false) &&
          _current.latestPayment?.status == 'pending' &&
          _current.latestPayment!.publicId.isNotEmpty) {
        _awaitingOnlineReturn = false;
        _checkOnlinePaymentStatus(silentIfPending: true);
      } else {
        _pollLiveUpdate();
      }
    }
  }

  Future<void> _pollLiveUpdate() async {
    if (!mounted || !_isForeground || _loadingPayment || _polling || !_needsLiveSync) return;
    _polling = true;
    try {
      final hasPendingOnline = (_current.latestPayment?.isOnline ?? false) &&
          _current.latestPayment?.status == 'pending' &&
          _current.latestPayment!.publicId.isNotEmpty;

      if (hasPendingOnline) {
        final providerLabel = _current.latestPayment!.providerLabel;
        final res = await widget.controller.checkPaymentStatus(_current.latestPayment!.publicId);
        if (!mounted) return;
        final changed = res.request.status != _current.status ||
            res.request.latestPayment?.status != _current.latestPayment?.status ||
            res.request.latestPayment?.receiptNumber != _current.latestPayment?.receiptNumber;
        if (changed) {
          setState(() => _current = res.request);
          _syncPollingTimer();
          if (res.status == 'paid') {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('$providerLabel payment confirmed! Your certificate has been issued.')),
            );
          }
        }
      } else {
        final detail = await widget.controller.getRequestDetail(_current.id);
        if (!mounted) return;
        final next = detail.request;
        final prevReleased = _current.certificateReleased;
        final prevStatus = _current.status;
        final prevBlotterStatus = _current.blotter?.status;
        final changed = next.status != _current.status ||
            next.certificateReleased != _current.certificateReleased ||
            next.blotter?.status != _current.blotter?.status ||
            next.blotter?.hearingAt != _current.blotter?.hearingAt ||
            next.blotter?.updates.length != _current.blotter?.updates.length ||
            next.latestPayment?.status != _current.latestPayment?.status ||
            next.latestPayment?.provider != _current.latestPayment?.provider ||
            next.latestPayment?.receiptNumber != _current.latestPayment?.receiptNumber;
        if (changed) {
          setState(() => _current = next);
          _syncPollingTimer();
          await widget.controller.refreshAll(silent: true);
          if (mounted && !prevReleased && next.certificateReleased) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Your certificate has been marked as claimed at Window 2.')),
            );
          } else if (mounted && next.blotter != null && prevBlotterStatus != next.blotter!.status) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Blotter Case #${next.blotter!.id} updated: ${next.blotter!.statusLabel}.')),
            );
          } else if (mounted && prevStatus != 'Completed' && next.status == 'Completed') {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  next.isCertificate
                      ? 'Payment confirmed! Your certificate has been issued.'
                      : 'Your blotter report has been accepted for mediation.',
                ),
              ),
            );
          }
        }
      }
    } catch (_) {
      // Quietly retry on next tick
    } finally {
      _polling = false;
    }
  }

  Future<void> _checkOnlinePaymentStatus({bool silentIfPending = false}) async {
    final publicId = _current.latestPayment?.publicId ?? '';
    final providerLabel = _current.latestPayment?.providerLabel ?? 'Online';
    if (publicId.isEmpty || _loadingPayment) return;

    setState(() => _loadingPayment = true);
    try {
      final res = await widget.controller.checkPaymentStatus(publicId);
      if (!mounted) return;
      setState(() => _current = res.request);
      _syncPollingTimer();
      final paid = res.status == 'paid';
      if (paid || !silentIfPending) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              paid
                  ? '$providerLabel payment confirmed! Your certificate has been issued.'
                  : 'Still waiting for $providerLabel confirmation. Complete checkout in your browser first.',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted && !silentIfPending) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString()), backgroundColor: AppColors.danger),
        );
      }
    } finally {
      if (mounted) setState(() => _loadingPayment = false);
    }
  }

  Future<void> _startOnlineCheckout(String provider) async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _loadingPayment = true);
    try {
      final res = await widget.controller.startOnlinePayment(_current.id, provider: provider);
      if (!mounted) return;
      setState(() {
        _current = res.request;
        _awaitingOnlineReturn = res.checkoutUrl != null;
      });
      _syncPollingTimer();
      if (res.checkoutUrl == null) {
        messenger.showSnackBar(SnackBar(content: Text(res.message)));
        return;
      }
      final checkoutUri = Uri.parse(res.checkoutUrl!);
      final launched = await launchUrl(
        checkoutUri,
        mode: LaunchMode.inAppBrowserView,
      );
      if (!launched) {
        await launchUrl(
          checkoutUri,
          mode: LaunchMode.externalApplication,
        );
      }
    } catch (e) {
      if (mounted) {
        messenger.showSnackBar(
          SnackBar(content: Text(e.toString()), backgroundColor: AppColors.danger),
        );
      }
    } finally {
      if (mounted) setState(() => _loadingPayment = false);
    }
  }

  Future<void> _selectCashPayment() async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _loadingPayment = true);
    try {
      final res = await widget.controller.selectCashPayment(_current.id);
      if (!mounted) return;
      setState(() => _current = res.request);
      _syncPollingTimer();
      messenger.showSnackBar(SnackBar(content: Text(res.message)));
    } catch (e) {
      if (mounted) {
        messenger.showSnackBar(
          SnackBar(content: Text(e.toString()), backgroundColor: AppColors.danger),
        );
      }
    } finally {
      if (mounted) setState(() => _loadingPayment = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final current = _current;
    final hasPendingMaya = current.latestPayment?.provider == 'maya' &&
        current.latestPayment?.status == 'pending' &&
        current.latestPayment!.publicId.isNotEmpty;
    final hasPendingPayPal = current.latestPayment?.provider == 'paypal' &&
        current.latestPayment?.status == 'pending' &&
        current.latestPayment!.publicId.isNotEmpty;
    final hasPendingOnline = hasPendingMaya || hasPendingPayPal;
    final mayaEnabled = widget.controller.dashboard?.mayaPaymentEnabled ?? true;
    final paypalEnabled = widget.controller.dashboard?.paypalPaymentEnabled ?? true;
    final showMaya = mayaEnabled || hasPendingMaya;
    final showPayPal = paypalEnabled || hasPendingPayPal;

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.78,
      maxChildSize: 0.94,
      builder: (_, scroll) => ListView(
        controller: scroll,
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(color: AppColors.border, borderRadius: BorderRadius.circular(99)),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(current.title, style: AppText.appBar),
                    const SizedBox(height: 3),
                    Text(
                      'Ref #${current.referenceNumber} · ${formatShortDate(current.createdAt)}',
                      style: AppText.caption,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              StatusBadge(label: current.displayStatus),
            ],
          ),
          const SizedBox(height: 16),

          // Progress Stepper
          FigmaCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: _ProgressStepper(
              step: current.progressStep,
              middleLabel: current.isBlotter
                  ? (current.blotter != null
                      ? (current.blotter!.hearingAt != null ? 'Scheduled' : 'Mediation')
                      : 'Review')
                  : (current.isAwaitingPayment ? 'Payment' : 'Review'),
              readyLabel: current.isBlotter
                  ? (current.status == 'Declined'
                      ? 'Declined'
                      : (current.blotter?.status == 'Settled'
                          ? 'Settled'
                          : (current.blotter?.status == 'Dismissed' ? 'Dismissed' : 'Resolved')))
                  : (current.status == 'Completed'
                      ? (current.certificateReleased
                          ? 'Released'
                          : (current.isForPickup ? 'For Pickup' : 'Issued'))
                      : (current.status == 'Declined' ? 'Declined' : 'Pickup')),
              declined: current.status == 'Declined' || current.blotter?.status == 'Dismissed',
              finalPending: current.isForPickup,
            ),
          ),
          const SizedBox(height: 14),

          // Certificate: Claimed Stamp or Digital QR Pickup Pass | Blotter: Mediation Schedule & Case Progress
          if (current.isCertificate) ...[
            if (current.certificateReleased)
              FigmaCard(
                color: AppColors.primarySoft,
                borderColor: AppColors.primaryBorder,
                padding: const EdgeInsets.all(18),
                child: Column(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: const BoxDecoration(
                        color: AppColors.primary,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.verified_rounded, color: AppColors.onDark, size: 26),
                    ),
                    const SizedBox(height: 10),
                    const Text('DOCUMENT CLAIMED & RELEASED', style: AppText.overline),
                    const SizedBox(height: 4),
                    Text(
                      current.certificateControlNumber != null
                          ? '#${current.certificateControlNumber!} · ${current.referenceNumber}'
                          : current.referenceNumber,
                      textAlign: TextAlign.center,
                      style: AppText.cardTitle.copyWith(color: AppColors.primaryDark),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Claimed on ${formatShortDate(current.certificateReleasedAt)}'
                      '${current.certificateClaimedBy != null ? ' by ${current.certificateClaimedBy}' : ''}.\n'
                      'This one-time pickup pass has already been redeemed.',
                      textAlign: TextAlign.center,
                      style: AppText.caption.copyWith(color: AppColors.primaryDark),
                    ),
                  ],
                ),
              )
            else
              FigmaCard(
                borderColor: AppColors.primaryBorder,
                padding: const EdgeInsets.all(18),
                child: Column(
                  children: [
                    const Text('DIGITAL QR PICKUP PASS', style: AppText.overline),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: 140,
                      height: 140,
                      child: QrImageView(
                        data: current.qrPayload,
                        size: 140,
                        eyeStyle: const QrEyeStyle(eyeShape: QrEyeShape.square, color: AppColors.deepForest),
                        dataModuleStyle: const QrDataModuleStyle(
                          dataModuleShape: QrDataModuleShape.square,
                          color: AppColors.deepForest,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      current.referenceNumber,
                      style: AppText.section.copyWith(color: AppColors.primary),
                    ),
                    if (current.certificateControlNumber != null) ...[
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppColors.primarySoft,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(color: AppColors.primaryBorder),
                        ),
                        child: Text(
                          'Certificate #${current.certificateControlNumber!}',
                          style: AppText.badge.copyWith(color: AppColors.primary),
                        ),
                      ),
                    ],
                    const SizedBox(height: 4),
                    const Text(
                      'Present this QR pass at Barangay Kay-Anlog Window 2',
                      textAlign: TextAlign.center,
                      style: AppText.caption,
                    ),
                  ],
                ),
              ),
          ] else ...[
            _BlotterStatusSummaryCard(request: current),
          ],
          const SizedBox(height: 14),

          FigmaCard(
            padding: const EdgeInsets.all(15),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _kv('Type', current.isCertificate ? 'Certificate Request' : 'Blotter / Mediation'),
                if (current.blotter != null) _kv('Case Number', 'Case #${current.blotter!.id}'),
                if (current.purpose != null) _kv('Purpose', current.purpose!),
                if (current.respondent != null) _kv('Respondent', current.respondent!),
                if (current.incidentDate != null) _kv('Incident Date', current.incidentDate!),
                if (current.blotter?.hearingAt != null)
                  _kv('Mediation Schedule', formatShortDate(current.blotter!.hearingAt)),
                _kv('Fee', current.feeLabel),
                if (current.certificateControlNumber != null) ...[
                  _kv('Certificate #', '#${current.certificateControlNumber!}'),
                  _kv(
                    'Release Status',
                    current.certificateReleased
                        ? 'RELEASED (${formatCompactDate(current.certificateReleasedAt)})'
                        : 'FOR PICKUP AT WINDOW 2',
                  ),
                ],
                if (current.latestPayment != null) ...[
                  _kv('Payment Method', current.latestPayment!.providerLabel),
                  _kv('Payment Status', current.latestPayment!.status.toUpperCase()),
                  if (current.latestPayment!.receiptNumber != null)
                    _kv('OR / Receipt #', current.latestPayment!.receiptNumber!),
                ],
                if (current.incident != null && current.incident!.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.canvas,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('INCIDENT DETAILS', style: AppText.overline),
                        const SizedBox(height: 5),
                        Text(current.incident!, style: AppText.body),
                      ],
                    ),
                  ),
                ],
                if (current.responseNote != null && current.responseNote!.isNotEmpty) ...[
                  const Divider(height: 18, color: AppColors.border),
                  Text('Staff Note', style: AppText.captionBold.copyWith(color: AppColors.primary)),
                  const SizedBox(height: 4),
                  Text(current.responseNote!, style: AppText.body),
                ],
              ],
            ),
          ),

          if (current.blotter != null && current.blotter!.updates.isNotEmpty) ...[
            const SizedBox(height: 18),
            Row(
              children: [
                const Expanded(child: Text('Case Timeline', style: AppText.section)),
                Text(
                  'Latest first',
                  style: AppText.badge.copyWith(color: AppColors.muted),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Builder(
              builder: (_) {
                final timeline = current.blotter!.updates.reversed.toList();
                return FigmaCard(
                  padding: const EdgeInsets.fromLTRB(14, 16, 14, 16),
                  child: Column(
                    children: List.generate(timeline.length, (i) {
                      final u = timeline[i];
                      final isLatest = i == 0;
                      final isLast = i == timeline.length - 1;
                      return IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            SizedBox(
                              width: 22,
                              child: Column(
                                children: [
                                  Container(
                                    width: isLatest ? 16 : 12,
                                    height: isLatest ? 16 : 12,
                                    margin: EdgeInsets.only(top: isLatest ? 2 : 4),
                                    decoration: BoxDecoration(
                                      color: isLatest ? AppColors.primary : AppColors.primarySoft,
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: isLatest
                                            ? AppColors.primarySoft
                                            : AppColors.primaryBorder,
                                        width: isLatest ? 3 : 1.5,
                                      ),
                                    ),
                                  ),
                                  if (!isLast)
                                    Expanded(
                                      child: Container(
                                        width: 2,
                                        margin: const EdgeInsets.symmetric(vertical: 3),
                                        color: AppColors.primaryBorder,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Padding(
                                padding: EdgeInsets.only(bottom: isLast ? 0 : 14),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            u.statusLabel,
                                            style: AppText.captionBold.copyWith(
                                              color: isLatest ? AppColors.primary : AppColors.ink,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Text(
                                          formatCompactDate(u.createdAt),
                                          style: AppText.badge.copyWith(
                                            color: AppColors.hint,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      u.message,
                                      style: isLatest ? AppText.body : AppText.caption,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                  ),
                );
              },
            ),
          ],

          if (current.isAwaitingPayment) ...[
            const SizedBox(height: 18),
            const Text('Settle Certificate Fee', style: AppText.section),
            const SizedBox(height: 10),
            if (showMaya) ...[
              FilledButton.icon(
                onPressed: _loadingPayment ? null : () => _startOnlineCheckout('maya'),
                icon: const Icon(Icons.qr_code_2_rounded),
                label: Text(
                  hasPendingMaya
                      ? 'Continue to Maya / QRPh'
                      : 'Pay with Maya / QRPh (${current.feeLabel})',
                ),
              ),
              const SizedBox(height: 10),
            ],
            if (showPayPal) ...[
              if (!showMaya)
                FilledButton.icon(
                  onPressed: _loadingPayment ? null : () => _startOnlineCheckout('paypal'),
                  icon: const Icon(Icons.account_balance_wallet_outlined),
                  label: Text(hasPendingPayPal ? 'Continue to PayPal' : 'Pay Online via PayPal'),
                )
              else
                OutlinedButton.icon(
                  onPressed: _loadingPayment ? null : () => _startOnlineCheckout('paypal'),
                  icon: const Icon(Icons.account_balance_wallet_outlined),
                  label: Text(hasPendingPayPal ? 'Continue to PayPal' : 'Pay Online via PayPal'),
                ),
              const SizedBox(height: 10),
            ],
            if (!showMaya && !showPayPal)
              FilledButton.icon(
                onPressed: _loadingPayment ? null : _selectCashPayment,
                icon: const Icon(Icons.payments_outlined),
                label: Text('Pay Cash at Barangay Hall (${current.feeLabel})'),
              )
            else
              OutlinedButton.icon(
                onPressed: _loadingPayment ? null : _selectCashPayment,
                icon: const Icon(Icons.payments_outlined),
                label: Text('Pay Cash at Barangay Hall (${current.feeLabel})'),
              ),
            if (hasPendingOnline) ...[
              const SizedBox(height: 8),
              TextButton.icon(
                style: TextButton.styleFrom(
                  minimumSize: const Size(double.infinity, 48),
                  foregroundColor: AppColors.primary,
                ),
                onPressed: _loadingPayment ? null : () => _checkOnlinePaymentStatus(),
                icon: const Icon(Icons.sync_rounded, size: 18),
                label: Text('Check ${current.latestPayment!.providerLabel} Payment Status'),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _BlotterStatusSummaryCard extends StatelessWidget {
  const _BlotterStatusSummaryCard({required this.request});

  final ServiceRequestModel request;

  @override
  Widget build(BuildContext context) {
    final blotter = request.blotter;
    final tone = StatusBadge.toneForStatus(request.displayStatus);
    final (bg, border, iconBg, iconFg, icon) = switch (tone) {
      StatusTone.success => (
          AppColors.primarySoft,
          AppColors.primaryBorder,
          AppColors.primary,
          AppColors.onDark,
          Icons.verified_rounded,
        ),
      StatusTone.info => (
          AppColors.infoSoft,
          AppColors.border,
          AppColors.info,
          AppColors.onDark,
          Icons.event_available_rounded,
        ),
      StatusTone.danger => (
          AppColors.dangerSoft,
          AppColors.dangerBorder,
          AppColors.danger,
          AppColors.onDark,
          Icons.cancel_outlined,
        ),
      _ => (
          AppColors.amberSoft,
          AppColors.border,
          AppColors.amberDark,
          AppColors.onDark,
          Icons.gavel_rounded,
        ),
    };

    final heading = switch (blotter?.status) {
      'Scheduled' => 'MEDIATION HEARING SCHEDULED',
      'Mediation' => 'MEDIATION IN PROGRESS',
      'Settled' => 'BLOTTER CASE SETTLED',
      'Dismissed' => 'BLOTTER CASE DISMISSED',
      'Accepted' => 'CASE ACCEPTED FOR MEDIATION',
      _ => request.status == 'Declined' ? 'BLOTTER REQUEST DECLINED' : 'AWAITING BARANGAY REVIEW',
    };

    final summary = switch (blotter?.status) {
      'Scheduled' => blotter?.hearingAt != null
          ? 'Please attend barangay mediation on ${formatShortDate(blotter!.hearingAt)} at the Barangay Hall Lupon.'
          : 'Your mediation schedule has been set by barangay staff.',
      'Mediation' => 'Barangay mediation is currently underway. Follow case updates below.',
      'Settled' => 'Both parties reached a resolution and this blotter case is now closed.',
      'Dismissed' => 'This blotter case has been dismissed and closed by barangay staff.',
      'Accepted' => 'Logged as Case #${blotter!.id}. Staff will set your mediation hearing schedule soon.',
      _ => request.status == 'Declined'
          ? 'Please read the staff note below for details.'
          : 'Your blotter report has been submitted and is waiting for barangay staff verification.',
    };

    return FigmaCard(
      color: bg,
      borderColor: border,
      padding: const EdgeInsets.all(16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: iconFg, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(heading, style: AppText.overline),
                const SizedBox(height: 3),
                if (blotter?.hearingAt != null && blotter!.status == 'Scheduled') ...[
                  Text(
                    formatShortDate(blotter.hearingAt),
                    style: AppText.cardTitle.copyWith(color: AppColors.ink),
                  ),
                  const SizedBox(height: 3),
                ],
                Text(summary, style: AppText.caption.copyWith(color: AppColors.ink)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
