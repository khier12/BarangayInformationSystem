import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../data/models/models.dart';
import '../../../../data/repositories/app_controller.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../incidents/views/report_incident_screen.dart';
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

  void _openIncidentDetail(IncidentReportModel incident) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.74,
        maxChildSize: 0.92,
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
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: AppColors.dangerSoft,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.report_problem_outlined, color: AppColors.danger, size: 22),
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
            const SizedBox(height: 16),
            FigmaCard(
              padding: const EdgeInsets.all(15),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _kv('Location', incident.location),
                  _kv('Assigned Team', incident.assignedTeamLabel ?? incident.suggestedTeamLabel),
                  _kv('Confidentiality', incident.keepIdentityConfidential ? 'Identity Hidden' : 'Standard'),
                  if (incident.hasEvidence) _kv('Evidence', incident.evidenceOriginalName ?? 'Attached'),
                  const Divider(height: 20, color: AppColors.border),
                  Text('Incident Details', style: AppText.captionBold.copyWith(color: AppColors.muted)),
                  const SizedBox(height: 5),
                  Text(incident.description, style: AppText.body),
                ],
              ),
            ),
            if (incident.updates.isNotEmpty) ...[
              const SizedBox(height: 18),
              const Text('Live Response Timeline', style: AppText.section),
              const SizedBox(height: 10),
              FigmaCard(
                padding: const EdgeInsets.all(14),
                child: Column(
                  children: List.generate(incident.updates.length, (i) {
                    final u = incident.updates[i];
                    final isLast = i == incident.updates.length - 1;
                    return Padding(
                      padding: EdgeInsets.only(bottom: isLast ? 0 : 12),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Container(
                              width: 10,
                              height: 10,
                              decoration: BoxDecoration(
                                color: i == 0 ? AppColors.primary : AppColors.primaryBorder,
                                shape: BoxShape.circle,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${u.status} · ${formatShortDate(u.createdAt)}',
                                  style: AppText.captionBold,
                                ),
                                const SizedBox(height: 2),
                                Text(u.message, style: AppText.caption),
                              ],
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
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final requests = widget.controller.requests;
    final incidents = widget.controller.incidents;
    final totalCount = requests.length + incidents.length;

    final inReviewCount = requests.where((r) => r.status == 'Pending').length;
    final readyCount = requests.where((r) => r.status == 'Awaiting Payment').length;
    final completedCount = requests.where((r) => r.status == 'Completed').length;
    final incidentCount = incidents.length;

    final filters = [
      ('All', totalCount),
      ('In Review', inReviewCount),
      ('Ready', readyCount),
      ('Completed', completedCount),
      ('Incidents', incidentCount),
    ];

    // Featured top active request
    ServiceRequestModel? featured;
    if (_filter != 'Incidents') {
      final matchingReqs = requests.where((r) {
        return switch (_filter) {
          'In Review' => r.status == 'Pending',
          'Ready' => r.status == 'Awaiting Payment',
          'Completed' => r.status == 'Completed',
          _ => true,
        };
      }).toList();
      if (matchingReqs.isNotEmpty) {
        featured = matchingReqs.first;
      }
    }

    // Unified Recent Activity (requests + incidents sorted by most recent)
    final historyEntries = <_HistoryEntry>[];
    if (_filter != 'Incidents') {
      for (final r in requests) {
        if (featured != null && r.id == featured.id) continue;
        final matches = switch (_filter) {
          'In Review' => r.status == 'Pending',
          'Ready' => r.status == 'Awaiting Payment',
          'Completed' => r.status == 'Completed',
          _ => true,
        };
        if (matches) {
          historyEntries.add(
            _HistoryEntry(
              title: r.title,
              subtitle: '#${r.referenceNumber} · ${formatShortDate(r.createdAt)}',
              status: r.status,
              icon: r.isCertificate ? Icons.description_outlined : Icons.gavel_rounded,
              iconBg: r.isCertificate ? AppColors.primarySoft : AppColors.amberSoft,
              iconColor: r.isCertificate ? AppColors.primary : AppColors.amberDark,
              sortDate: r.updatedAt ?? r.createdAt ?? DateTime(2000),
              onTap: () => _openRequestDetail(r),
            ),
          );
        }
      }
    }
    if (_filter == 'All' || _filter == 'Incidents') {
      for (final inc in incidents) {
        historyEntries.add(
          _HistoryEntry(
            title: 'Incident Report (${inc.categoryLabel})',
            subtitle: '#${inc.referenceNumber} · ${formatShortDate(inc.createdAt)}',
            status: inc.status,
            icon: Icons.report_problem_outlined,
            iconBg: AppColors.dangerSoft,
            iconColor: AppColors.danger,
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
        onRefresh: () => widget.controller.refreshAll(),
        child: ListView(
          padding: const EdgeInsets.only(bottom: 28),
          children: [
            // Rounded Deep Forest Hero Header with Interactive Status KPI Strip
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
                              'My Requests',
                              style: AppText.pageTitle.copyWith(color: AppColors.onDark),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Track document progress, fees & incident reports',
                              style: AppText.caption.copyWith(
                                color: AppColors.onDarkMuted,
                                fontWeight: FontWeight.w500,
                              ),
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
                          onTap: () => widget.controller.refreshAll(),
                          child: SizedBox(
                            width: 48,
                            height: 48,
                            child: widget.controller.isLoadingDashboard
                                ? const Center(
                                    child: SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2.2,
                                        color: AppColors.onDark,
                                      ),
                                    ),
                                  )
                                : const Icon(
                                    Icons.refresh_rounded,
                                    color: AppColors.onDark,
                                    size: 24,
                                  ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  // 3-Column Interactive Status Summary Strip
                  Row(
                    children: [
                      Expanded(
                        child: _StatusKpiTile(
                          label: 'In Review',
                          count: inReviewCount,
                          dotColor: AppColors.amber,
                          selected: _filter == 'In Review',
                          onTap: () => setState(() => _filter = _filter == 'In Review' ? 'All' : 'In Review'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _StatusKpiTile(
                          label: 'Ready / Pay',
                          count: readyCount,
                          dotColor: AppColors.infoSoft,
                          selected: _filter == 'Ready',
                          onTap: () => setState(() => _filter = _filter == 'Ready' ? 'All' : 'Ready'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _StatusKpiTile(
                          label: 'Completed',
                          count: completedCount,
                          dotColor: AppColors.primaryBorder,
                          selected: _filter == 'Completed',
                          onTap: () => setState(() => _filter = _filter == 'Completed' ? 'All' : 'Completed'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // Horizontal Filter Chips with Live Counts
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: filters.map((entry) {
                  final (key, count) = entry;
                  final selected = key == _filter;
                  final label = count > 0 || key == 'All' ? '$key ($count)' : key;
                  return Padding(
                    padding: const EdgeInsets.only(right: 10),
                    child: ChoiceChip(
                      label: Text(label),
                      selected: selected,
                      onSelected: (_) => setState(() => _filter = key),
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

            // Featured Active Request Card with Visual Stepper
            if (featured != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                child: _FeaturedStepperCard(
                  request: featured,
                  onTap: () => _openRequestDetail(featured!),
                ),
              ),

            // Recent Activity Section
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Recent Activity',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.section,
                        ),
                      ),
                      if (historyEntries.isNotEmpty) ...[
                        const SizedBox(width: 8),
                        Text(
                          '${historyEntries.length} ${historyEntries.length == 1 ? 'record' : 'records'}',
                          style: AppText.caption,
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 10),
                  if (historyEntries.isEmpty && featured == null)
                    FigmaCard(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        children: [
                          Container(
                            width: 56,
                            height: 56,
                            decoration: BoxDecoration(
                              color: AppColors.primarySoft,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Icon(
                              _filter == 'All' ? Icons.assignment_outlined : Icons.filter_alt_off_outlined,
                              size: 28,
                              color: AppColors.primary,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            _filter == 'All' ? 'No requests or reports yet' : 'No "$_filter" records',
                            style: AppText.cardTitle,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _filter == 'All'
                                ? 'Your submitted barangay certificates, blotters, and incident reports will appear here.'
                                : 'Try switching back to All to see your other barangay records.',
                            textAlign: TextAlign.center,
                            style: AppText.caption,
                          ),
                          if (_filter != 'All') ...[
                            const SizedBox(height: 14),
                            OutlinedButton(
                              onPressed: () => setState(() => _filter = 'All'),
                              child: const Text('Show All Records'),
                            ),
                          ],
                        ],
                      ),
                    )
                  else if (historyEntries.isEmpty)
                    FigmaCard(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                      child: Row(
                        children: [
                          const Icon(Icons.check_circle_outline_rounded, color: AppColors.primary, size: 20),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Your latest matching request is highlighted above.',
                              style: AppText.caption,
                            ),
                          ),
                        ],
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
                                width: 44,
                                height: 44,
                                decoration: BoxDecoration(
                                  color: item.iconBg,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Icon(item.icon, color: item.iconColor, size: 22),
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
                              const Icon(Icons.chevron_right_rounded, color: AppColors.muted, size: 20),
                            ],
                          ),
                        ),
                      ),
                    ),
                  const SizedBox(height: 14),
                  FilledButton.icon(
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => RequestCertificateScreen(
                            controller: widget.controller,
                            onGoToRequests: widget.onGoToRequests,
                            onGoToHome: widget.onBackToHome,
                          ),
                        ),
                      );
                    },
                    icon: const Icon(Icons.add_circle_outline_rounded, size: 20),
                    label: const Text('Request New Certificate'),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: () {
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
                    icon: const Icon(Icons.campaign_outlined, size: 20, color: AppColors.primary),
                    label: const Text('Report Community Incident'),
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

class _StatusKpiTile extends StatelessWidget {
  const _StatusKpiTile({
    required this.label,
    required this.count,
    required this.dotColor,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final int count;
  final Color dotColor;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected
          ? AppColors.primary
          : AppColors.onDark.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected
                  ? AppColors.primaryBorder
                  : AppColors.onDark.withValues(alpha: 0.12),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 7,
                    height: 7,
                    decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.badge.copyWith(color: AppColors.onDarkSubtle),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                '$count',
                style: AppText.appBar.copyWith(color: AppColors.onDark),
              ),
            ],
          ),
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

    return FigmaCard(
      borderColor: needsPay ? AppColors.amber : AppColors.primary,
      borderWidth: 1.5,
      padding: const EdgeInsets.all(16),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: needsPay ? AppColors.amber : AppColors.primary,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        'ACTIVE REQUEST',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.overline.copyWith(
                          color: needsPay ? AppColors.amberDark : AppColors.primary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              StatusBadge(label: request.status),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: request.isCertificate ? AppColors.primarySoft : AppColors.amberSoft,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  request.isCertificate ? Icons.description_outlined : Icons.gavel_rounded,
                  color: request.isCertificate ? AppColors.primary : AppColors.amberDark,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(request.title, style: AppText.section),
                    const SizedBox(height: 2),
                    Text(
                      'Ref #${request.referenceNumber} · ${formatShortDate(request.createdAt)}',
                      style: AppText.caption,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _ProgressStepper(
            step: step,
            readyLabel: request.status == 'Completed' ? 'Released' : 'Ready',
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: needsPay ? AppColors.amberSoft : AppColors.primarySoft,
              borderRadius: BorderRadius.circular(11),
            ),
            child: Row(
              children: [
                Icon(
                  needsPay ? Icons.payments_outlined : Icons.qr_code_2_rounded,
                  size: 18,
                  color: needsPay ? AppColors.amberDark : AppColors.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    needsPay
                        ? 'Settle fee (${request.feeLabel}) & open QR Pass'
                        : 'Open Digital QR Pickup Pass',
                    style: AppText.captionBold.copyWith(
                      color: needsPay ? AppColors.amberDark : AppColors.primary,
                    ),
                  ),
                ),
                Icon(
                  Icons.arrow_forward_rounded,
                  size: 17,
                  color: needsPay ? AppColors.amberDark : AppColors.primary,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Connected 3-step visual progress indicator shared by the featured card and detail sheet.
class _ProgressStepper extends StatelessWidget {
  const _ProgressStepper({required this.step, this.readyLabel = 'Ready'});

  final int step;
  final String readyLabel;

  @override
  Widget build(BuildContext context) {
    Widget node(int index, String label) {
      final completed = step > index || (index == 3 && step >= 3);
      final current = step == index && !completed;
      final active = completed || current;

      return Column(
        children: [
          Container(
            width: 26,
            height: 26,
            decoration: BoxDecoration(
              color: completed
                  ? AppColors.primary
                  : (current ? AppColors.primarySoft : AppColors.surfaceMuted),
              shape: BoxShape.circle,
              border: Border.all(
                color: active ? AppColors.primary : AppColors.border,
                width: current ? 1.8 : 1.2,
              ),
            ),
            child: Center(
              child: completed
                  ? const Icon(Icons.check_rounded, size: 15, color: AppColors.onDark)
                  : Text(
                      '$index',
                      style: AppText.badge.copyWith(
                        color: active ? AppColors.primary : AppColors.muted,
                      ),
                    ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            textAlign: TextAlign.center,
            style: AppText.badge.copyWith(
              color: active ? AppColors.ink : AppColors.muted,
              fontWeight: active ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ],
      );
    }

    Widget connector(bool filled) {
      return Expanded(
        child: Padding(
          padding: const EdgeInsets.only(bottom: 20),
          child: Container(
            height: 3,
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
        connector(step >= 2),
        node(2, 'Review'),
        connector(step >= 3),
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

Future<void> showRequestDetailSheet(
  BuildContext context,
  AppController controller,
  ServiceRequestModel initialRequest,
) async {
  var current = initialRequest;
  bool loadingPayment = false;

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.8,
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
                StatusBadge(label: current.status),
              ],
            ),
            const SizedBox(height: 16),

            // Progress Stepper
            FigmaCard(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: _ProgressStepper(
                step: current.progressStep,
                readyLabel: current.status == 'Completed' ? 'Released' : 'Ready',
              ),
            ),
            const SizedBox(height: 14),

            // Scannable Digital QR Pickup Pass
            FigmaCard(
              borderColor: AppColors.primaryBorder,
              padding: const EdgeInsets.all(18),
              child: Column(
                children: [
                  const Text('DIGITAL QR PICKUP PASS', style: AppText.overline),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: SizedBox(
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
                  ),
                  const SizedBox(height: 10),
                  Text(
                    current.referenceNumber,
                    style: AppText.section.copyWith(color: AppColors.primary),
                  ),
                  const SizedBox(height: 3),
                  const Text(
                    'Present this QR pass at Barangay Kay-Anlog Window 2',
                    textAlign: TextAlign.center,
                    style: AppText.caption,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            FigmaCard(
              padding: const EdgeInsets.all(15),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _kv('Type', current.isCertificate ? 'Certificate Request' : 'Blotter / Mediation'),
                  if (current.purpose != null) _kv('Purpose', current.purpose!),
                  if (current.respondent != null) _kv('Respondent', current.respondent!),
                  if (current.incident != null) _kv('Incident', current.incident!),
                  _kv('Fee', current.feeLabel),
                  if (current.latestPayment != null) ...[
                    _kv('Payment Method', current.latestPayment!.providerLabel),
                    _kv('Payment Status', current.latestPayment!.status.toUpperCase()),
                    if (current.latestPayment!.receiptNumber != null)
                      _kv('OR / Receipt #', current.latestPayment!.receiptNumber!),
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

            if (current.isAwaitingPayment) ...[
              const SizedBox(height: 18),
              const Text('Settle Certificate Fee', style: AppText.section),
              const SizedBox(height: 10),
              FilledButton.icon(
                onPressed: loadingPayment
                    ? null
                    : () async {
                        setState(() => loadingPayment = true);
                        try {
                          final res = await controller.selectCashPayment(current.id);
                          setState(() => current = res.request);
                          if (ctx.mounted) {
                            ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text(res.message)));
                          }
                        } catch (e) {
                          if (ctx.mounted) {
                            ScaffoldMessenger.of(ctx).showSnackBar(
                              SnackBar(content: Text(e.toString()), backgroundColor: AppColors.danger),
                            );
                          }
                        } finally {
                          if (ctx.mounted) setState(() => loadingPayment = false);
                        }
                      },
                icon: const Icon(Icons.payments_outlined),
                label: Text('Pay Cash at Barangay Hall (${current.feeLabel})'),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: loadingPayment
                    ? null
                    : () async {
                        setState(() => loadingPayment = true);
                        try {
                          final res = await controller.startOnlinePayment(current.id);
                          setState(() => current = res.request);
                          if (res.checkoutUrl != null) {
                            await launchUrl(Uri.parse(res.checkoutUrl!), mode: LaunchMode.externalApplication);
                          }
                        } catch (e) {
                          if (ctx.mounted) {
                            ScaffoldMessenger.of(ctx).showSnackBar(
                              SnackBar(content: Text(e.toString()), backgroundColor: AppColors.danger),
                            );
                          }
                        } finally {
                          if (ctx.mounted) setState(() => loadingPayment = false);
                        }
                      },
                icon: const Icon(Icons.qr_code_scanner_rounded),
                label: const Text('Pay Online via QRPh (PayMongo)'),
              ),
            ],
          ],
        ),
      ),
    ),
  );
}
