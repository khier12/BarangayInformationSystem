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
  final _customPurposeController = TextEditingController();
  final _notesController = TextEditingController();

  late String _selectedType;
  String _selectedPurpose = _purposeOptions.first;
  String _selectedClaimOption = _claimOptions.first;
  bool _submitting = false;
  String? _error;

  static const _purposeOptions = [
    'Local Employment Requirement',
    'Bank / Government ID Requirement',
    'Medical / DSWD Assistance',
    'School / Scholarship Requirement',
    'Business Permit / Renewal',
    'Other (Specify)',
  ];

  static const _claimOptions = [
    'Barangay Hall Express Pickup',
    'Authorized Representative Pickup',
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
    _customPurposeController.dispose();
    _notesController.dispose();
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

    final basePurpose = _selectedPurpose == 'Other (Specify)'
        ? _customPurposeController.text.trim()
        : _selectedPurpose;
    final notes = _notesController.text.trim();
    var combinedPurpose = notes.isEmpty ? basePurpose : '$basePurpose — $notes';
    if (combinedPurpose.length > 255) {
      combinedPurpose = combinedPurpose.substring(0, 255);
    }

    try {
      final created = await widget.controller.submitCertificateRequest(
        certificateType: _selectedType,
        purpose: combinedPurpose,
      );
      if (!mounted) return;
      final resident = widget.controller.user?.resident;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => ConfirmationScreen(
            title: 'Request Submitted!',
            subtitle:
                'Your ${created.title} request has been queued.\nYou will receive an update once ready.',
            referenceNumber: created.referenceNumber,
            itemTitle: created.title,
            residentName: resident?.fullName ?? widget.controller.user?.name ?? 'Resident',
            statusLabel: created.status,
            qrPayload: created.qrPayload,
            details: [
              ('Claim Window', 'Barangay Hall · Window 2'),
              ('Claim Option', _selectedClaimOption),
              ('Document Fee', created.feeAmount > 0 ? '${created.feeLabel} (Pay upon approval)' : 'Free'),
              ('SMS Updates', resident?.contactNumber ?? widget.controller.user?.email ?? '-'),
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
      appBar: const KayAnlogAppBar(title: 'Request Certificate'),
      body: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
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
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.primary),
                  ),
                  StatusBadge(label: 'Verified Profile', tone: StatusTone.success),
                ],
              ),
              const SizedBox(height: 12),

              // Pre-filled Verified Applicant Card (1:1 match to Screens/05)
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.primarySoft,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.primaryBorder),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Applicant: ${resident?.fullName ?? widget.controller.user?.name ?? ''}',
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.ink,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${resident?.residentCode ?? 'Verified'} · ${resident?.address ?? 'Barangay Kay-Anlog'}',
                      style: const TextStyle(fontSize: 12, color: AppColors.primary, fontWeight: FontWeight.w500),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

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

              const Text('Document Type *', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.ink)),
              const SizedBox(height: 6),
              DropdownButtonFormField<String>(
                initialValue: services.any((s) => s.type == _selectedType) ? _selectedType : null,
                items: services
                    .map(
                      (s) => DropdownMenuItem<String>(
                        value: s.type,
                        child: Text(s.type),
                      ),
                    )
                    .toList(),
                onChanged: (val) {
                  if (val != null) setState(() => _selectedType = val);
                },
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.description_outlined, size: 20, color: AppColors.muted),
                ),
              ),
              const SizedBox(height: 14),

              const Text('Purpose of Request *', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.ink)),
              const SizedBox(height: 6),
              DropdownButtonFormField<String>(
                initialValue: _selectedPurpose,
                items: _purposeOptions
                    .map((p) => DropdownMenuItem<String>(value: p, child: Text(p)))
                    .toList(),
                onChanged: (val) {
                  if (val != null) setState(() => _selectedPurpose = val);
                },
              ),
              if (_selectedPurpose == 'Other (Specify)') ...[
                const SizedBox(height: 10),
                TextFormField(
                  controller: _customPurposeController,
                  maxLength: 200,
                  decoration: const InputDecoration(hintText: 'Specify your purpose...'),
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? 'Please specify your purpose.' : null,
                ),
              ],
              const SizedBox(height: 14),

              const Text('Claim Option *', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.ink)),
              const SizedBox(height: 6),
              DropdownButtonFormField<String>(
                initialValue: _selectedClaimOption,
                items: _claimOptions
                    .map((c) => DropdownMenuItem<String>(value: c, child: Text(c)))
                    .toList(),
                onChanged: (val) {
                  if (val != null) setState(() => _selectedClaimOption = val);
                },
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.schedule_rounded, size: 20, color: AppColors.muted),
                ),
              ),
              const SizedBox(height: 14),

              const Text('Additional Notes (Optional)', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.ink)),
              const SizedBox(height: 6),
              TextFormField(
                controller: _notesController,
                textInputAction: TextInputAction.done,
                decoration: const InputDecoration(
                  hintText: 'e.g. Will claim after 3:30 PM today',
                ),
              ),
              const SizedBox(height: 16),

              // Total Processing Fee Card (1:1 match to Screens/05)
              FigmaCard(
                padding: const EdgeInsets.all(16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Total Processing Fee',
                            style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: AppColors.ink),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'Payable at Barangay Treasury or online QRPh',
                            style: TextStyle(fontSize: 11.5, color: AppColors.muted),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      currentSvc?.feeLabel ?? '₱50.00',
                      style: const TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.w800,
                        color: AppColors.primary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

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
