import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../data/models/models.dart';
import '../../../../data/repositories/app_controller.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../confirmation/views/confirmation_screen.dart';

class ReportIncidentScreen extends StatefulWidget {
  const ReportIncidentScreen({
    super.key,
    required this.controller,
    required this.onGoToRequests,
    this.onGoToHome,
  });

  final AppController controller;
  final VoidCallback onGoToRequests;
  final VoidCallback? onGoToHome;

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

  Future<void> _pickPhotoFrom(ImageSource source) async {
    try {
      final picked = await _picker.pickImage(source: source, imageQuality: 80);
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

  Future<void> _choosePhotoSource() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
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
              const Text('Attach Photo Evidence', style: AppText.section),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: () => Navigator.of(ctx).pop(ImageSource.camera),
                icon: const Icon(Icons.photo_camera_outlined),
                label: const Text('Take Photo with Camera'),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: () => Navigator.of(ctx).pop(ImageSource.gallery),
                icon: const Icon(Icons.photo_library_outlined, color: AppColors.primary),
                label: const Text('Choose from Photo Gallery'),
              ),
            ],
          ),
        ),
      ),
    );
    if (source != null) {
      await _pickPhotoFrom(source);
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
            onHomePressed: widget.onGoToHome,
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
          IncidentCategoryItem(key: 'noise_complaint', label: 'Noise', team: 'tanod', teamLabel: 'Barangay Tanod'),
          IncidentCategoryItem(key: 'public_disturbance', label: 'Dispute', team: 'tanod', teamLabel: 'Barangay Tanod'),
          IncidentCategoryItem(key: 'suspicious_activity', label: 'Safety', team: 'leadership', teamLabel: 'Leadership'),
          IncidentCategoryItem(key: 'infrastructure', label: 'Streetlight', team: 'maintenance', teamLabel: 'Maintenance'),
        ];
    final tanodPhone = dash?.tanodPhone ?? '(049) 545-8120';

    return Scaffold(
      appBar: const KayAnlogAppBar(title: 'Report Incident'),
      body: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 24/7 Barangay Tanod Emergency Banner (1:1 match to Screens/08)
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.dangerSoft,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.dangerBorder, width: 1.2),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '24/7 Barangay Tanod Emergency',
                            style: AppText.fieldLabel.copyWith(
                              color: AppColors.danger,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'For urgent threats, call $tanodPhone',
                            style: AppText.caption,
                          ),
                        ],
                      ),
                    ),
                    Material(
                      color: AppColors.danger,
                      borderRadius: BorderRadius.circular(12),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () {
                          final digits = tanodPhone.replaceAll(RegExp(r'[^0-9+]'), '');
                          launchUrl(Uri.parse('tel:$digits'));
                        },
                        child: const SizedBox(
                          width: 48,
                          height: 48,
                          child: Icon(Icons.phone_in_talk_rounded, color: AppColors.onDark, size: 22),
                        ),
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
                    border: Border.all(color: AppColors.dangerBorder),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.error_outline_rounded, color: AppColors.danger, size: 18),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _error!,
                          style: AppText.captionBold.copyWith(color: AppColors.danger, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
              ],

              const Text('Incident Category *', style: AppText.fieldLabel),
              const SizedBox(height: 8),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: categories.map((cat) {
                  final selected = cat.key == _selectedCategory;
                  return ChoiceChip(
                    label: Text(cat.label),
                    selected: selected,
                    onSelected: (_) => setState(() => _selectedCategory = cat.key),
                    selectedColor: AppColors.primary,
                    backgroundColor: AppColors.surface,
                    materialTapTargetSize: MaterialTapTargetSize.padded,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    labelStyle: AppText.captionBold.copyWith(
                      color: selected ? AppColors.onDark : AppColors.muted,
                      fontWeight: FontWeight.w600,
                    ),
                    side: BorderSide(color: selected ? AppColors.primary : AppColors.border),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    showCheckmark: false,
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),

              const Text('Location / Purok *', style: AppText.fieldLabel),
              const SizedBox(height: 6),
              TextFormField(
                controller: _locationController,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  hintText: 'Purok 4, Ilang-Ilang St., Kay-Anlog',
                  prefixIcon: Icon(Icons.location_on_outlined, size: 20, color: AppColors.primary),
                ),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Please specify the incident location.' : null,
              ),
              const SizedBox(height: 16),

              const Text('Describe What Happened *', style: AppText.fieldLabel),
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
              const SizedBox(height: 14),

              // Attach Photo Evidence Box with Camera/Gallery picker & Remove action
              Material(
                color: _evidence != null ? AppColors.primarySoft : AppColors.surfaceMuted,
                borderRadius: BorderRadius.circular(14),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: _choosePhotoSource,
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 14),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: _evidence != null ? AppColors.primary : AppColors.border,
                        width: 1.2,
                      ),
                    ),
                    child: Column(
                      children: [
                        Icon(
                          _evidence != null ? Icons.check_circle_rounded : Icons.camera_alt_outlined,
                          color: AppColors.primary,
                          size: 28,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _evidence != null
                              ? 'Attached: ${_evidence!.name}'
                              : 'Attach Photo Evidence (Optional)',
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.fieldLabel,
                        ),
                        const SizedBox(height: 3),
                        Text(
                          _evidence != null
                              ? 'Tap to replace · Camera or Gallery'
                              : 'Camera or Gallery · JPG/PNG up to 20 MB',
                          style: AppText.caption,
                        ),
                        if (_evidence != null) ...[
                          const SizedBox(height: 8),
                          TextButton.icon(
                            onPressed: () => setState(() => _evidence = null),
                            icon: const Icon(Icons.delete_outline_rounded, size: 18, color: AppColors.danger),
                            label: Text(
                              'Remove Photo',
                              style: AppText.captionBold.copyWith(color: AppColors.danger),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),

              FigmaCard(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                child: SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  value: _confidential,
                  onChanged: (v) => setState(() => _confidential = v),
                  activeTrackColor: AppColors.primary,
                  title: const Text('Keep my identity confidential', style: AppText.fieldLabel),
                  subtitle: const Text(
                    'Hide your name from field responders when appropriate.',
                    style: AppText.caption,
                  ),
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
                              child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.onDark),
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
