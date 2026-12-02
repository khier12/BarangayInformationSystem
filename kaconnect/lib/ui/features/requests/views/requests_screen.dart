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
            FigmaCard(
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
    final totalCount = requests.length + incidents.length;

    final filters = ['All', 'In Review', 'Ready', 'Completed', 'Incidents'];

    // Featured top active request (matches Screens/07_My_Requests_Tracker.png)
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

    // Unified Recent Request History (requests + incidents cleanly sorted by date like Screens/07)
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
            sortDate: inc.createdAt ?? DateTime(2000),
            onTap: () => _openIncidentDetail(inc),
          ),
        );
      }
    }
    historyEntries.sort((a, b) => b.sortDate.compareTo(a.sortDate));

    return Scaffold(
      appBar: KayAnlogAppBar(
        title: 'My Requests',
        showBackButton: true,
        onBack: widget.onBackToHome,
      ),
      body: RefreshIndicator(
        color: AppColors.primary,
        onRefresh: () => widget.controller.refreshAll(),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(0, 14, 0, 28),
          children: [
            // Clean Horizontal Filter Chips (1:1 match to Screens/07)
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: filters.map((f) {
                  final selected = f == _filter;
                  final label = f == 'All' ? 'All ($totalCount)' : f;
                  return Padding(
                    padding: const EdgeInsets.only(right: 10),
                    child: ChoiceChip(
                      label: Text(label),
                      selected: selected,
                      onSelected: (_) => setState(() => _filter = f),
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
                  const Text(
                    'Recent Request History',
                    style: TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w800,
                      color: AppColors.ink,
                      letterSpacing: -0.2,
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (historyEntries.isEmpty && featured == null)
                    FigmaCard(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        children: [
                          const Icon(Icons.inbox_outlined, size: 34, color: AppColors.muted),
                          const SizedBox(height: 8),
                          Text(
                            _filter == 'All' ? 'No requests or incidents yet.' : 'No "$_filter" records.',
                            style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.ink),
                          ),
                        ],
                      ),
                    )
                  else if (historyEntries.isEmpty)
                    const Padding(
                      padding: EdgeInsets.only(bottom: 10),
                      child: Text(
                        'No older requests in this filter.',
                        style: TextStyle(fontSize: 12.5, color: AppColors.muted),
                      ),
                    )
                  else
                    ...historyEntries.map(
                      (item) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: FigmaCard(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                          onTap: item.onTap,
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      item.title,
                                      style: const TextStyle(
                                        fontSize: 14.5,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.ink,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      item.subtitle,
                                      style: const TextStyle(fontSize: 11.5, color: AppColors.muted),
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
                  const SizedBox(height: 12),
                  FilledButton(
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
                    child: const Text('+ Request New Certificate'),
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
    required this.sortDate,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final String status;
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
    return FigmaCard(
      borderColor: AppColors.primary,
      borderWidth: 1.5,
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
                  style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: AppColors.ink),
                ),
              ),
              StatusBadge(label: request.status),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Ref #${request.referenceNumber} · Submitted ${formatShortDate(request.createdAt)}',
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
                : 'Tap to view Digital QR Pass →',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: request.isAwaitingPayment ? AppColors.amberDark : AppColors.primary,
            ),
          ),
        ],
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
        color: active ? AppColors.primarySoft : const Color(0xFFEDF1EE),
        borderRadius: BorderRadius.circular(8),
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
            FigmaCard(
              borderColor: AppColors.primaryBorder,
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
                    style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: AppColors.primary),
                  ),
                  const SizedBox(height: 2),
                  const Text(
                    'Present this QR pass at Barangay Kay-Anlog Window 2',
                    style: TextStyle(fontSize: 11.5, color: AppColors.muted),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            FigmaCard(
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
