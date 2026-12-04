import 'dart:async';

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

          return DraggableScrollableSheet(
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
                const SizedBox(height: 16),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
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
                      Text('Details', style: AppText.captionBold.copyWith(color: AppColors.muted)),
                      const SizedBox(height: 5),
                      Text(incident.description, style: AppText.body),
                    ],
                  ),
                ),
                if (incident.updates.isNotEmpty) ...[
                  const SizedBox(height: 18),
                  const Text('Response Timeline', style: AppText.section),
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
                                padding: const EdgeInsets.only(top: 5),
                                child: Container(
                                  width: 8,
                                  height: 8,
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

    // Unified Recent History (requests + incidents sorted by most recent)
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
              iconBg: AppColors.primarySoft,
              iconColor: AppColors.primary,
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
                                size: 22,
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
                            onGoToHome: widget.onBackToHome,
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
      borderColor: AppColors.primary,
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
                  style: AppText.section,
                ),
              ),
              const SizedBox(width: 8),
              StatusBadge(label: request.status),
            ],
          ),
          const SizedBox(height: 3),
          Text(
            'Ref #${request.referenceNumber} · ${formatShortDate(request.createdAt)}',
            style: AppText.caption,
          ),
          const SizedBox(height: 16),
          _ProgressStepper(
            step: step,
            readyLabel: request.status == 'Completed' ? 'Released' : 'Ready',
          ),
          const SizedBox(height: 14),
          Text(
            needsPay
                ? 'Tap to settle fee (${request.feeLabel}) & view QR Pass →'
                : 'Tap to view Digital QR Pass →',
            style: AppText.captionBold.copyWith(color: AppColors.primary),
          ),
        ],
      ),
    );
  }
}

/// Clean connected 3-step visual progress indicator.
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
            width: 24,
            height: 24,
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
                  ? const Icon(Icons.check_rounded, size: 14, color: AppColors.onDark)
                  : Text(
                      '$index',
                      style: AppText.badge.copyWith(
                        color: active ? AppColors.primary : AppColors.muted,
                      ),
                    ),
            ),
          ),
          const SizedBox(height: 5),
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
  bool _awaitingPayPalReturn = false;
  bool _polling = false;
  bool _isForeground = true;
  Timer? _liveTimer;

  bool get _needsLiveSync =>
      _current.status == 'Pending' || _current.status == 'Awaiting Payment';

  @override
  void initState() {
    super.initState();
    _current = widget.initialRequest;
    WidgetsBinding.instance.addObserver(this);
    widget.controller.addListener(_onControllerUpdated);
    _syncPollingTimer();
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
        latest.latestPayment?.status != _current.latestPayment?.status ||
        latest.latestPayment?.provider != _current.latestPayment?.provider ||
        latest.latestPayment?.receiptNumber != _current.latestPayment?.receiptNumber;
    if (!changed) return;

    final prevStatus = _current.status;
    setState(() => _current = latest);
    _syncPollingTimer();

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
      if (_awaitingPayPalReturn &&
          _current.latestPayment?.provider == 'paypal' &&
          _current.latestPayment?.status == 'pending' &&
          _current.latestPayment!.publicId.isNotEmpty) {
        _awaitingPayPalReturn = false;
        _checkPayPalStatus(silentIfPending: true);
      } else {
        _pollLiveUpdate();
      }
    }
  }

  Future<void> _pollLiveUpdate() async {
    if (!mounted || !_isForeground || _loadingPayment || _polling || !_needsLiveSync) return;
    _polling = true;
    try {
      final hasPendingPayPal = _current.latestPayment?.provider == 'paypal' &&
          _current.latestPayment?.status == 'pending' &&
          _current.latestPayment!.publicId.isNotEmpty;

      if (hasPendingPayPal) {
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
              const SnackBar(content: Text('PayPal payment confirmed! Your certificate has been issued.')),
            );
          }
        }
      } else {
        final detail = await widget.controller.getRequestDetail(_current.id);
        if (!mounted) return;
        final next = detail.request;
        final changed = next.status != _current.status ||
            next.latestPayment?.status != _current.latestPayment?.status ||
            next.latestPayment?.provider != _current.latestPayment?.provider ||
            next.latestPayment?.receiptNumber != _current.latestPayment?.receiptNumber;
        if (changed) {
          setState(() => _current = next);
          _syncPollingTimer();
          await widget.controller.refreshAll(silent: true);
          if (mounted && next.status == 'Completed') {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Payment confirmed! Your certificate has been issued.')),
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

  Future<void> _checkPayPalStatus({bool silentIfPending = false}) async {
    final publicId = _current.latestPayment?.publicId ?? '';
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
                  ? 'PayPal payment confirmed! Your certificate has been issued.'
                  : 'Still waiting for PayPal confirmation. Complete checkout in your browser first.',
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

  @override
  Widget build(BuildContext context) {
    final current = _current;
    final hasPendingPayPal = current.latestPayment?.provider == 'paypal' &&
        current.latestPayment?.status == 'pending' &&
        current.latestPayment!.publicId.isNotEmpty;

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
                if (current.certificateControlNumber != null)
                  _kv('Certificate #', '#${current.certificateControlNumber!}'),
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
              onPressed: _loadingPayment
                  ? null
                  : () async {
                      final messenger = ScaffoldMessenger.of(context);
                      setState(() => _loadingPayment = true);
                      try {
                        final res = await widget.controller.selectCashPayment(current.id);
                        if (!mounted) return;
                        setState(() => _current = res.request);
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
                    },
              icon: const Icon(Icons.payments_outlined),
              label: Text('Pay Cash at Barangay Hall (${current.feeLabel})'),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: _loadingPayment
                  ? null
                  : () async {
                      final messenger = ScaffoldMessenger.of(context);
                      setState(() => _loadingPayment = true);
                      try {
                        final res = await widget.controller.startOnlinePayment(current.id);
                        if (!mounted) return;
                        setState(() {
                          _current = res.request;
                          _awaitingPayPalReturn = true;
                        });
                        if (res.checkoutUrl != null) {
                          await launchUrl(Uri.parse(res.checkoutUrl!), mode: LaunchMode.externalApplication);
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
                    },
              icon: const Icon(Icons.account_balance_wallet_outlined),
              label: Text(hasPendingPayPal ? 'Continue to PayPal' : 'Pay Online via PayPal'),
            ),
            if (hasPendingPayPal) ...[
              const SizedBox(height: 8),
              TextButton.icon(
                style: TextButton.styleFrom(
                  minimumSize: const Size(double.infinity, 48),
                  foregroundColor: AppColors.primary,
                ),
                onPressed: _loadingPayment ? null : () => _checkPayPalStatus(),
                icon: const Icon(Icons.sync_rounded, size: 18),
                label: const Text('Check PayPal Payment Status'),
              ),
            ],
          ],
        ],
      ),
    );
  }
}
