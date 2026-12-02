import 'package:material_ui/material_ui.dart';

import '../../../../data/models/models.dart';
import '../../../../data/repositories/app_controller.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../confirmation/views/confirmation_screen.dart';

class RequestCertificateScreen extends StatefulWidget {
  const RequestCertificateScreen({
    super.key,
    required this.controller,
    this.initialType,
    required this.onGoToRequests,
  });

  final AppController controller;
  final String? initialType;
  final VoidCallback onGoToRequests;

  @override
  State<RequestCertificateScreen> createState() => _RequestCertificateScreenState();
}

class _RequestCertificateScreenState extends State<RequestCertificateScreen> {
  final _formKey = GlobalKey<FormState>();
  final _purposeController = TextEditingController();
  late String _selectedType;
  bool _submitting = false;
  String? _error;

  static const _quickPurposes = [
    'Local Employment Requirement',
    'Bank / Government ID Requirement',
    'Medical / DSWD Assistance',
    'School / Scholarship Requirement',
    'Business Permit Renewal',
  ];

  @override
  void initState() {
    super.initState();
    final services = widget.controller.dashboard?.services ?? const <ServiceCatalogItem>[];
    _selectedType = widget.initialType ??
        (services.isNotEmpty ? services.first.type : 'Barangay Clearance');
  }

  @override
  void dispose() {
    _purposeController.dispose();
    super.dispose();
  }

  ServiceCatalogItem? get _currentService {
    final services = widget.controller.dashboard?.services ?? const <ServiceCatalogItem>[];
    for (final s in services) {
      if (s.type == _selectedType) return s;
    }
    return services.isNotEmpty ? services.first : null;
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _submitting = true;
      _error = null;
    });

    try {
      final created = await widget.controller.submitCertificateRequest(
        certificateType: _selectedType,
        purpose: _purposeController.text.trim(),
      );
      if (!mounted) return;
      final resident = widget.controller.user?.resident;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => ConfirmationScreen(
            title: 'Request Submitted!',
            subtitle:
                'Your ${created.title} request is now queued in the Barangay Kay-Anlog staff dashboard for review.',
            referenceNumber: created.referenceNumber,
            itemTitle: created.title,
            residentName: resident?.fullName ?? widget.controller.user?.name ?? 'Resident',
            statusLabel: created.status,
            qrPayload: created.qrPayload,
            details: [
              ('Claim Window', 'Barangay Hall · Window 2'),
              ('Purpose', created.purpose ?? '-'),
              ('Document Fee', created.feeLabel),
              ('Contact', resident?.contactNumber ?? widget.controller.user?.email ?? '-'),
            ],
            onTrackPressed: widget.onGoToRequests,
          ),
        ),
      );
    } catch (e) {
      if (mounted) {
        setState(() => _error = e.toString());
      }
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final resident = widget.controller.user?.resident;
    final services = widget.controller.dashboard?.services ?? const <ServiceCatalogItem>[];
    final currentSvc = _currentService;

    return Scaffold(
      appBar: AppBar(title: const Text('Request Certificate')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Step 2 of 2 · Confirm Details',
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: AppColors.muted),
                  ),
                  StatusBadge(label: 'Verified Profile', tone: StatusTone.success),
                ],
              ),
              const SizedBox(height: 12),

              // Pre-filled Verified Applicant Card (Matches Figma Screen 05)
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.primarySoft,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFCDE6D6)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Applicant: ${resident?.fullName ?? widget.controller.user?.name ?? ''}',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: AppColors.ink,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${resident?.residentCode ?? 'Verified'} · ${resident?.address ?? 'Barangay Kay-Anlog'}',
                      style: const TextStyle(fontSize: 12, color: AppColors.muted),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              if (_error != null) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.dangerSoft,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    _error!,
                    style: const TextStyle(color: AppColors.danger, fontSize: 12.5, fontWeight: FontWeight.w600),
                  ),
                ),
                const SizedBox(height: 14),
              ],

              const Text('Document Type *', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              DropdownButtonFormField<String>(
                initialValue: services.any((s) => s.type == _selectedType) ? _selectedType : null,
                items: services
                    .map(
                      (s) => DropdownMenuItem<String>(
                        value: s.type,
                        child: Text('${s.type} (${s.feeLabel})'),
                      ),
                    )
                    .toList(),
                onChanged: (val) {
                  if (val != null) setState(() => _selectedType = val);
                },
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.description_outlined, size: 20, color: AppColors.primary),
                ),
              ),
              const SizedBox(height: 16),

              const Text('Purpose of Request *', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              TextFormField(
                controller: _purposeController,
                maxLength: 255,
                maxLines: 2,
                decoration: const InputDecoration(
                  hintText: 'e.g. Local Employment Requirement, Postal ID, Scholarship...',
                ),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Please enter the purpose of your request.' : null,
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: _quickPurposes
                    .map(
                      (p) => ActionChip(
                        label: Text(p, style: const TextStyle(fontSize: 11.5)),
                        backgroundColor: AppColors.surface,
                        side: const BorderSide(color: AppColors.border),
                        onPressed: () => setState(() => _purposeController.text = p),
                      ),
                    )
                    .toList(),
              ),
              const SizedBox(height: 18),

              // Total Processing Fee Card
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Total Processing Fee',
                            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.ink),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'Pay via QRPh online or Cash at Barangay Hall once approved',
                            style: TextStyle(fontSize: 11, color: AppColors.muted),
                          ),
                        ],
                      ),
                      const SizedBox(width: 8),
                      Text(
                        currentSvc?.feeLabel ?? '₱50.00',
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: AppColors.primary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 22),

              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _submitting ? null : () => Navigator.of(context).pop(),
                      child: const Text('Cancel'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      onPressed: _submitting ? null : _submit,
                      child: _submitting
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                            )
                          : const Text('Submit Request'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
