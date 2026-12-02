import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../data/models/models.dart';
import '../../../../data/repositories/app_controller.dart';
import '../../../core/theme/app_theme.dart';
import '../../confirmation/views/confirmation_screen.dart';

class ReportIncidentScreen extends StatefulWidget {
  const ReportIncidentScreen({
    super.key,
    required this.controller,
    required this.onGoToRequests,
  });

  final AppController controller;
  final VoidCallback onGoToRequests;

  @override
  State<ReportIncidentScreen> createState() => _ReportIncidentScreenState();
}

class _ReportIncidentScreenState extends State<ReportIncidentScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _locationController;
  final _descriptionController = TextEditingController();
  final _picker = ImagePicker();

  String _selectedCategory = 'noise_complaint';
  bool _confidential = false;
  XFile? _evidence;
  bool _submitting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _locationController = TextEditingController(
      text: widget.controller.user?.resident?.address ?? '',
    );
    final cats = widget.controller.dashboard?.incidentCategories ?? const <IncidentCategoryItem>[];
    if (cats.isNotEmpty) {
      _selectedCategory = cats.first.key;
    }
  }

  @override
  void dispose() {
    _locationController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto() async {
    try {
      final picked = await _picker.pickImage(source: ImageSource.gallery, imageQuality: 80);
      if (picked != null && mounted) {
        setState(() => _evidence = picked);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not select photo: $e')),
        );
      }
    }
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _submitting = true;
      _error = null;
    });

    try {
      final report = await widget.controller.submitIncidentReport(
        category: _selectedCategory,
        location: _locationController.text.trim(),
        description: _descriptionController.text.trim(),
        keepIdentityConfidential: _confidential,
        evidence: _evidence,
      );
      if (!mounted) return;
      final resident = widget.controller.user?.resident;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => ConfirmationScreen(
            title: 'Incident Reported!',
            subtitle:
                'Your report has been logged with Barangay Kay-Anlog and routed to ${report.suggestedTeamLabel}.',
            referenceNumber: report.referenceNumber,
            itemTitle: report.categoryLabel,
            residentName: _confidential
                ? 'Identity Kept Confidential'
                : (resident?.fullName ?? widget.controller.user?.name ?? 'Resident'),
            statusLabel: report.status,
            qrPayload: 'KAY-ANLOG-INCIDENT|${report.referenceNumber}|STATUS:${report.status}',
            details: [
              ('Location', report.location),
              ('Responding Team', report.suggestedTeamLabel),
              ('Photo Evidence', report.hasEvidence ? (report.evidenceOriginalName ?? 'Attached') : 'None'),
            ],
            onTrackPressed: widget.onGoToRequests,
          ),
        ),
      );
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final dash = widget.controller.dashboard;
    final categories = dash?.incidentCategories ??
        const [
          IncidentCategoryItem(key: 'noise_complaint', label: 'Noise Complaint', team: 'tanod', teamLabel: 'Barangay Tanod'),
          IncidentCategoryItem(key: 'public_disturbance', label: 'Public Disturbance', team: 'tanod', teamLabel: 'Barangay Tanod'),
          IncidentCategoryItem(key: 'infrastructure', label: 'Streetlight / Infrastructure', team: 'maintenance', teamLabel: 'Maintenance'),
          IncidentCategoryItem(key: 'garbage_sanitation', label: 'Garbage / Sanitation', team: 'maintenance', teamLabel: 'Maintenance'),
          IncidentCategoryItem(key: 'other', label: 'Other', team: 'admin', teamLabel: 'Barangay Staff'),
        ];
    final tanodPhone = dash?.tanodPhone ?? '(049) 545-8120';

    return Scaffold(
      appBar: AppBar(title: const Text('Report Incident')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 24/7 Barangay Tanod Emergency Banner (Matches Figma Screen 08)
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.dangerSoft,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFF3C4C2)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            '24/7 Barangay Tanod Emergency',
                            style: TextStyle(
                              color: AppColors.danger,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'For urgent threats, call $tanodPhone',
                            style: const TextStyle(color: Color(0xFF8C2520), fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Call Tanod Desk',
                      onPressed: () {
                        final digits = tanodPhone.replaceAll(RegExp(r'[^0-9+]'), '');
                        launchUrl(Uri.parse('tel:$digits'));
                      },
                      icon: const Icon(Icons.phone_in_talk_rounded, color: Colors.white, size: 20),
                      style: IconButton.styleFrom(
                        backgroundColor: AppColors.danger,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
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

              const Text('Incident Category *', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: categories.map((cat) {
                  final selected = cat.key == _selectedCategory;
                  return ChoiceChip(
                    label: Text(cat.label),
                    selected: selected,
                    onSelected: (_) => setState(() => _selectedCategory = cat.key),
                    selectedColor: AppColors.primary,
                    backgroundColor: AppColors.surface,
                    labelStyle: TextStyle(
                      color: selected ? Colors.white : AppColors.ink,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                    side: BorderSide(color: selected ? AppColors.primary : AppColors.border),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
                    showCheckmark: false,
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),

              const Text('Location / Purok *', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              TextFormField(
                controller: _locationController,
                decoration: const InputDecoration(
                  hintText: 'e.g. Purok 4, Ilang-Ilang St., Kay-Anlog',
                  prefixIcon: Icon(Icons.location_on_outlined, size: 20, color: AppColors.primary),
                ),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Please specify the incident location.' : null,
              ),
              const SizedBox(height: 16),

              const Text('Describe What Happened *', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              TextFormField(
                controller: _descriptionController,
                maxLines: 4,
                decoration: const InputDecoration(
                  hintText: 'Describe the concern, time, and landmarks so Barangay Tanod can respond quickly...',
                ),
                validator: (v) {
                  if (v == null || v.trim().length < 10) {
                    return 'Please provide at least 10 characters of details.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),

              Card(
                child: SwitchListTile.adaptive(
                  value: _confidential,
                  onChanged: (v) => setState(() => _confidential = v),
                  activeTrackColor: AppColors.primary,
                  title: const Text(
                    'Keep my identity confidential',
                    style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: AppColors.ink),
                  ),
                  subtitle: const Text(
                    'Hide your name from field responders when appropriate.',
                    style: TextStyle(fontSize: 11.5, color: AppColors.muted),
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // Attach Photo Evidence Box (Matches Figma Screen 08)
              InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: _pickPhoto,
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 14),
                  decoration: BoxDecoration(
                    color: _evidence != null ? AppColors.primarySoft : AppColors.surface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: _evidence != null ? AppColors.primary : AppColors.border,
                      width: 1.4,
                    ),
                  ),
                  child: Column(
                    children: [
                      Icon(
                        _evidence != null ? Icons.check_circle_rounded : Icons.camera_alt_outlined,
                        color: AppColors.primary,
                        size: 26,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        _evidence != null
                            ? 'Attached: ${_evidence!.name}'
                            : 'Attach Photo Evidence (Optional)',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppColors.ink,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _evidence != null ? 'Tap to change photo' : 'JPG or PNG · Max 20 MB',
                        style: const TextStyle(fontSize: 11.5, color: AppColors.muted),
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
                          : const Text('Submit Report'),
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
