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
    required this.onGoToRequests,
  });

  final AppController controller;
  final VoidCallback onGoToRequests;

  @override
  State<RequestsScreen> createState() => _RequestsScreenState();
}

class _RequestsScreenState extends State<RequestsScreen> {
  int _segment = 0; // 0 = Service Requests, 1 = Incident Reports
  String _statusFilter = 'All';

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
        initialChildSize: 0.72,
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
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: Text(
                    incident.categoryLabel,
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.ink),
                  ),
                ),
                StatusBadge(label: incident.status),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'Ref #${incident.referenceNumber} · ${formatShortDate(incident.createdAt)}',
              style: const TextStyle(fontSize: 12, color: AppColors.muted),
            ),
            const SizedBox(height: 14),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _kv('Location', incident.location),
                    _kv('Assigned Team', incident.assignedTeamLabel ?? incident.suggestedTeamLabel),
                    _kv('Confidentiality', incident.keepIdentityConfidential ? 'Identity Hidden' : 'Standard'),
                    if (incident.hasEvidence) _kv('Evidence', incident.evidenceOriginalName ?? 'Attached'),
                    const Divider(height: 18),
                    const Text('Details', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.muted)),
                    const SizedBox(height: 4),
                    Text(incident.description, style: const TextStyle(fontSize: 13.5, color: AppColors.ink, height: 1.45)),
                  ],
                ),
              ),
            ),
            if (incident.updates.isNotEmpty) ...[
              const SizedBox(height: 16),
              const Text('Live Response Timeline', style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: AppColors.ink)),
              const SizedBox(height: 10),
              ...incident.updates.map(
                (u) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.fiber_manual_record, size: 11, color: AppColors.primary),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${u.status} · ${formatShortDate(u.createdAt)}',
                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.ink),
                            ),
                            const SizedBox(height: 2),
                            Text(u.message, style: const TextStyle(fontSize: 12.5, color: AppColors.muted)),
                          ],
                        ),
                      ),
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

  @override
  Widget build(BuildContext context) {
    final requests = widget.controller.requests;
    final incidents = widget.controller.incidents;
    final reqFilters = ['All', 'Pending', 'Awaiting Payment', 'Completed', 'Declined'];
    final filteredRequests = _statusFilter == 'All'
        ? requests
        : requests.where((r) => r.status == _statusFilter).toList();

    final featured = filteredRequests.isNotEmpty ? filteredRequests.first : null;
    final rest = filteredRequests.length > 1 ? filteredRequests.sublist(1) : const <ServiceRequestModel>[];

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Requests'),
        automaticallyImplyLeading: false,
      ),
      body: RefreshIndicator(
        color: AppColors.primary,
        onRefresh: () => widget.controller.refreshAll(),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 28),
          children: [
            // Switch between Service Requests and Incident Reports
            SegmentedButton<int>(
              segments: [
                ButtonSegment(value: 0, label: Text('Requests (${requests.length})')),
                ButtonSegment(value: 1, label: Text('Incidents (${incidents.length})')),
              ],
              selected: {_segment},
              onSelectionChanged: (s) => setState(() => _segment = s.first),
              style: ButtonStyle(
                backgroundColor: WidgetStateProperty.resolveWith(
                  (states) => states.contains(WidgetState.selected) ? AppColors.primarySoft : AppColors.surface,
                ),
                foregroundColor: WidgetStateProperty.resolveWith(
                  (states) => states.contains(WidgetState.selected) ? AppColors.primary : AppColors.muted,
                ),
              ),
            ),
            const SizedBox(height: 14),

            if (_segment == 0) ...[
              // Status Filter Chips (Matches Figma Screen 07)
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: reqFilters.map((f) {
                    final selected = f == _statusFilter;
                    final label = f == 'All' ? 'All (${requests.length})' : f;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(label),
                        selected: selected,
                        onSelected: (_) => setState(() => _statusFilter = f),
                        selectedColor: AppColors.primary,
                        backgroundColor: AppColors.surface,
                        labelStyle: TextStyle(
                          color: selected ? Colors.white : AppColors.ink,
                          fontSize: 12,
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

              if (featured != null) ...[
                _FeaturedStepperCard(
                  request: featured,
                  onTap: () => _openRequestDetail(featured),
                ),
                const SizedBox(height: 18),
              ] else
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      children: [
                        const Icon(Icons.inbox_outlined, size: 36, color: AppColors.muted),
                        const SizedBox(height: 8),
                        Text(
                          _statusFilter == 'All'
                              ? 'No service requests yet.'
                              : 'No "$_statusFilter" requests.',
                          style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.ink),
                        ),
                      ],
                    ),
                  ),
                ),

              if (rest.isNotEmpty) ...[
                const Text(
                  'Recent Request History',
                  style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: AppColors.ink),
                ),
                const SizedBox(height: 10),
                ...rest.map(
                  (r) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Card(
                      child: InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: () => _openRequestDetail(r),
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      r.title,
                                      style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.ink,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      '#${r.referenceNumber} · ${formatShortDate(r.createdAt)}',
                                      style: const TextStyle(fontSize: 11.5, color: AppColors.muted),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              StatusBadge(label: r.status),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 14),
              FilledButton.icon(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => RequestCertificateScreen(
                        controller: widget.controller,
                        onGoToRequests: widget.onGoToRequests,
                      ),
                    ),
                  );
                },
                icon: const Icon(Icons.add_rounded),
                label: const Text('Request New Certificate'),
              ),
            ] else ...[
              if (incidents.isEmpty)
                const Card(
                  child: Padding(
                    padding: EdgeInsets.all(20),
                    child: Column(
                      children: [
                        Icon(Icons.shield_outlined, size: 36, color: AppColors.muted),
                        SizedBox(height: 8),
                        Text('No incident reports filed yet.', style: TextStyle(fontWeight: FontWeight.w700)),
                      ],
                    ),
                  ),
                )
              else
                ...incidents.map(
                  (inc) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Card(
                      child: InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: () => _openIncidentDetail(inc),
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      inc.categoryLabel,
                                      style: const TextStyle(
                                        fontSize: 14.5,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.ink,
                                      ),
                                    ),
                                  ),
                                  StatusBadge(label: inc.status),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '#${inc.referenceNumber} · ${inc.location}',
                                style: const TextStyle(fontSize: 12, color: AppColors.muted),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                inc.description,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 12.5, color: AppColors.ink),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: 14),
              FilledButton.icon(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => ReportIncidentScreen(
                        controller: widget.controller,
                        onGoToRequests: widget.onGoToRequests,
                      ),
                    ),
                  );
                },
                icon: const Icon(Icons.report_problem_outlined),
                label: const Text('Report Community Incident'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _FeaturedStepperCard extends StatelessWidget {
  const _FeaturedStepperCard({required this.request, required this.onTap});

  final ServiceRequestModel request;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final step = request.progressStep;
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      request.title,
                      style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: AppColors.ink),
                    ),
                  ),
                  StatusBadge(label: request.status),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'Ref #${request.referenceNumber} · ${formatShortDate(request.createdAt)}',
                style: const TextStyle(fontSize: 12, color: AppColors.muted),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(child: _StepPill(label: '1. Submitted', active: step >= 1)),
                  const SizedBox(width: 6),
                  Expanded(child: _StepPill(label: '2. Review', active: step >= 2)),
                  const SizedBox(width: 6),
                  Expanded(child: _StepPill(label: '3. Ready', active: step >= 3)),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                request.isAwaitingPayment
                    ? 'Tap to settle fee (${request.feeLabel}) & view Digital QR Pass →'
                    : 'Tap to view Digital QR Pass & full details →',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: request.isAwaitingPayment ? AppColors.amberDark : AppColors.primary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StepPill extends StatelessWidget {
  const _StepPill({required this.label, required this.active});

  final String label;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 6),
      decoration: BoxDecoration(
        color: active ? AppColors.primarySoft : const Color(0xFFF1F4F2),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: active ? AppColors.primary.withValues(alpha: 0.35) : AppColors.border),
      ),
      child: Text(
        label,
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: active ? AppColors.primary : AppColors.muted,
        ),
      ),
    );
  }
}

Widget _kv(String k, String v) {
  return Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(k, style: const TextStyle(fontSize: 12.5, color: AppColors.muted)),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            v,
            textAlign: TextAlign.right,
            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.ink),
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
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: Text(
                    current.title,
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.ink),
                  ),
                ),
                StatusBadge(label: current.status),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'Ref #${current.referenceNumber} · ${formatShortDate(current.createdAt)}',
              style: const TextStyle(fontSize: 12, color: AppColors.muted),
            ),
            const SizedBox(height: 16),

            // Scannable Digital QR Pickup Pass
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    QrImageView(
                      data: current.qrPayload,
                      size: 136,
                      eyeStyle: const QrEyeStyle(eyeShape: QrEyeShape.square, color: AppColors.deepForest),
                      dataModuleStyle:
                          const QrDataModuleStyle(dataModuleShape: QrDataModuleShape.square, color: AppColors.deepForest),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      current.referenceNumber,
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: AppColors.ink),
                    ),
                    const SizedBox(height: 2),
                    const Text(
                      'Present this QR pass at Barangay Kay-Anlog Window 2',
                      style: TextStyle(fontSize: 11.5, color: AppColors.muted),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),

            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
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
                      const Divider(height: 18),
                      const Text('Staff Note', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.primary)),
                      const SizedBox(height: 4),
                      Text(current.responseNote!, style: const TextStyle(fontSize: 13, color: AppColors.ink)),
                    ],
                  ],
                ),
              ),
            ),

            if (current.isAwaitingPayment) ...[
              const SizedBox(height: 16),
              const Text(
                'Settle Certificate Fee',
                style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: AppColors.ink),
              ),
              const SizedBox(height: 8),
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
