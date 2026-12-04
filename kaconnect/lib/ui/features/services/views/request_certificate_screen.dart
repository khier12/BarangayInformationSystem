import 'package:flutter/services.dart';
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
    this.onGoToHome,
  });

  final AppController controller;
  final String? initialType;
  final VoidCallback onGoToRequests;
  final VoidCallback? onGoToHome;

  @override
  State<RequestCertificateScreen> createState() => _RequestCertificateScreenState();
}

class _RequestCertificateScreenState extends State<RequestCertificateScreen> {
  final _formKey = GlobalKey<FormState>();
  final _customPurposeController = TextEditingController();
  final _notesController = TextEditingController();

  late String _selectedType;
  String _selectedPurpose = _purposeOptions.first.$2;
  String _selectedClaimOption = _claimOptions.first.$1;
  bool _submitting = false;
  String? _error;

  static const _purposeOptions = <(String label, String value)>[
    ('Employment', 'Local Employment Requirement'),
    ('Bank / Gov ID', 'Bank / Government ID Requirement'),
    ('Medical / DSWD', 'Medical / DSWD Assistance'),
    ('School / Scholarship', 'School / Scholarship Requirement'),
    ('Business Permit', 'Business Permit / Renewal'),
    ('Other', 'Other (Specify)'),
  ];

  static const _claimOptions = <(String title, String subtitle, IconData icon)>[
    (
      'Barangay Hall Express Pickup',
      'Claim personally at Window 2 with a valid ID',
      Icons.storefront_outlined,
    ),
    (
      'Authorized Representative Pickup',
      'Bring signed authorization letter & valid IDs',
      Icons.people_outline_rounded,
    ),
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

  IconData _iconForCategory(String category) {
    return switch (category.toLowerCase()) {
      'residency' => Icons.home_work_outlined,
      'indigency' => Icons.volunteer_activism_outlined,
      'business' => Icons.storefront_outlined,
      _ => Icons.verified_user_outlined,
    };
  }

  Future<void> _openDocumentPicker() async {
    final services = widget.controller.dashboard?.services ?? const <ServiceCatalogItem>[];
    if (services.length <= 1) return;

    final picked = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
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
              const Text('Select Document Type', style: AppText.section),
              const SizedBox(height: 4),
              const Text(
                'Choose the barangay certificate you want to request.',
                style: AppText.caption,
              ),
              const SizedBox(height: 14),
              ...services.map((svc) {
                final selected = svc.type == _selectedType;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: FigmaCard(
                    padding: const EdgeInsets.all(14),
                    color: selected ? AppColors.primarySoft : AppColors.surface,
                    borderColor: selected ? AppColors.primary : AppColors.border,
                    borderWidth: selected ? 1.5 : 1.0,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      Navigator.of(ctx).pop(svc.type);
                    },
                    child: Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: selected ? AppColors.primary : AppColors.primarySoft,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(
                            _iconForCategory(svc.category),
                            color: selected ? AppColors.onDark : AppColors.primary,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(svc.type, style: AppText.cardTitle),
                              const SizedBox(height: 2),
                              Text(
                                '${svc.turnaround} · Valid ${svc.validity}',
                                style: AppText.caption,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          svc.feeLabel,
                          style: AppText.cardTitle.copyWith(color: AppColors.primary),
                        ),
                      ],
                    ),
                  ),
                );
              }),
            ],
          ),
        ),
      ),
    );

    if (picked != null && mounted && picked != _selectedType) {
      setState(() => _selectedType = picked);
    }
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
            onHomePressed: widget.onGoToHome,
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
    final isFree = (currentSvc?.feeAmount ?? 50) <= 0;
    final feeLabel = currentSvc?.feeLabel ?? '₱50.00';
    final canSwitchDocument = services.length > 1;

    return Scaffold(
      appBar: const KayAnlogAppBar(title: 'Request Certificate'),
      body: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Step Indicator + Verified Pill
              Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.initialType != null
                          ? 'Step 2 of 2 · Confirm Details'
                          : 'Confirm Certificate Details',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.captionBold.copyWith(color: AppColors.primary),
                    ),
                  ),
                  const SizedBox(width: 8),
                  const StatusBadge(label: 'Verified Profile', tone: StatusTone.success),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Container(
                      height: 4,
                      decoration: BoxDecoration(
                        color: AppColors.primary,
                        borderRadius: BorderRadius.circular(99),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Container(
                      height: 4,
                      decoration: BoxDecoration(
                        color: AppColors.primary,
                        borderRadius: BorderRadius.circular(99),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Deep Forest Document + Verified Applicant Card (30% secondary brand surface)
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.deepForest,
                  borderRadius: BorderRadius.circular(18),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.deepForest.withValues(alpha: 0.14),
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: AppColors.primary,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            _iconForCategory(currentSvc?.category ?? 'clearance'),
                            color: AppColors.onDark,
                            size: 22,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'SELECTED DOCUMENT',
                                style: AppText.overline.copyWith(color: AppColors.onDarkSubtle),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                _selectedType,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: AppText.section.copyWith(color: AppColors.onDark),
                              ),
                              if (currentSvc != null) ...[
                                const SizedBox(height: 3),
                                Text(
                                  '${currentSvc.turnaround} · Valid ${currentSvc.validity}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppText.caption.copyWith(color: AppColors.onDarkMuted),
                                ),
                              ],
                            ],
                          ),
                        ),
                        if (canSwitchDocument) ...[
                          const SizedBox(width: 8),
                          Material(
                            color: AppColors.onDark.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(10),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(10),
                              onTap: _openDocumentPicker,
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                child: Text(
                                  'Change',
                                  style: AppText.badge.copyWith(color: AppColors.onDark),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        color: AppColors.onDark.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.onDark.withValues(alpha: 0.12)),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.verified_user_rounded,
                            color: AppColors.onDarkSubtle,
                            size: 18,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  resident?.fullName ?? widget.controller.user?.name ?? 'Verified Resident',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppText.captionBold.copyWith(color: AppColors.onDark),
                                ),
                                const SizedBox(height: 1),
                                Text(
                                  '${resident?.residentCode ?? 'Verified'} · ${resident?.address ?? 'Barangay Kay-Anlog'}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppText.badge.copyWith(
                                    color: AppColors.onDarkMuted,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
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
                          style: AppText.captionBold.copyWith(color: AppColors.danger),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
              ],

              // Grouped White Form Card (60% neutral surface)
              FigmaCard(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // 1. Purpose of Request — 1-tap quick chips
                    const Text('Purpose of Request *', style: AppText.fieldLabel),
                    const SizedBox(height: 4),
                    const Text(
                      'Tap what you need this certificate for.',
                      style: AppText.caption,
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _purposeOptions.map((option) {
                        final (chipLabel, value) = option;
                        final selected = _selectedPurpose == value;
                        return ChoiceChip(
                          label: Text(chipLabel),
                          selected: selected,
                          onSelected: (_) {
                            HapticFeedback.selectionClick();
                            setState(() => _selectedPurpose = value);
                          },
                          selectedColor: AppColors.primary,
                          backgroundColor: AppColors.canvas,
                          visualDensity: VisualDensity.compact,
                          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                          labelStyle: AppText.captionBold.copyWith(
                            color: selected ? AppColors.onDark : AppColors.ink,
                          ),
                          side: BorderSide(
                            color: selected ? AppColors.primary : AppColors.border,
                          ),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
                          showCheckmark: false,
                        );
                      }).toList(),
                    ),
                    if (_selectedPurpose == 'Other (Specify)') ...[
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _customPurposeController,
                        maxLength: 200,
                        decoration: const InputDecoration(
                          hintText: 'Specify your purpose (e.g. Passport renewal)',
                          prefixIcon: Icon(Icons.edit_outlined, size: 18, color: AppColors.muted),
                        ),
                        validator: (v) =>
                            (v == null || v.trim().isEmpty) ? 'Please specify your purpose.' : null,
                      ),
                    ],

                    const Divider(height: 28, color: AppColors.border),

                    // 2. Claim Option — 1-tap visual radio cards
                    const Text('How Will You Claim It? *', style: AppText.fieldLabel),
                    const SizedBox(height: 10),
                    ..._claimOptions.map((opt) {
                      final (title, subtitle, icon) = opt;
                      final selected = _selectedClaimOption == title;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Material(
                          color: selected ? AppColors.primarySoft : AppColors.canvas,
                          borderRadius: BorderRadius.circular(13),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(13),
                            onTap: () {
                              HapticFeedback.selectionClick();
                              setState(() => _selectedClaimOption = title);
                            },
                            child: Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(13),
                                border: Border.all(
                                  color: selected ? AppColors.primary : AppColors.border,
                                  width: selected ? 1.5 : 1.0,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 38,
                                    height: 38,
                                    decoration: BoxDecoration(
                                      color: selected ? AppColors.primary : AppColors.surface,
                                      borderRadius: BorderRadius.circular(10),
                                      border: selected
                                          ? null
                                          : Border.all(color: AppColors.border),
                                    ),
                                    child: Icon(
                                      icon,
                                      size: 19,
                                      color: selected ? AppColors.onDark : AppColors.muted,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          title,
                                          style: AppText.captionBold.copyWith(
                                            color: selected ? AppColors.primaryDark : AppColors.ink,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(subtitle, style: AppText.caption),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Icon(
                                    selected
                                        ? Icons.check_circle_rounded
                                        : Icons.radio_button_unchecked_rounded,
                                    color: selected ? AppColors.primary : AppColors.hint,
                                    size: 20,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    }),

                    const Divider(height: 22, color: AppColors.border),

                    // 3. Additional Notes (Optional)
                    const Text('Additional Notes (Optional)', style: AppText.fieldLabel),
                    const SizedBox(height: 6),
                    TextFormField(
                      controller: _notesController,
                      maxLines: 2,
                      minLines: 1,
                      textInputAction: TextInputAction.done,
                      decoration: const InputDecoration(
                        hintText: 'e.g. Will claim after 3:30 PM today',
                        prefixIcon: Icon(Icons.notes_rounded, size: 19, color: AppColors.muted),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // Reassuring "What happens next" strip
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
                decoration: BoxDecoration(
                  color: AppColors.primarySoft,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.primaryBorder),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Padding(
                      padding: EdgeInsets.only(top: 1),
                      child: Icon(Icons.info_outline_rounded, size: 17, color: AppColors.primary),
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Text(
                        isFree
                            ? 'Staff will verify your record and issue this certificate at no cost.'
                            : 'No upfront payment required. Once staff approves your request, settle via PayPal or Cash at Window 2.',
                        style: AppText.caption.copyWith(
                          color: AppColors.primaryDark,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),

      // Pinned Sticky Fee Summary & Submit CTA Bar
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: AppColors.surface,
          border: const Border(top: BorderSide(color: AppColors.border)),
          boxShadow: [
            BoxShadow(
              color: AppColors.deepForest.withValues(alpha: 0.06),
              blurRadius: 14,
              offset: const Offset(0, -4),
            ),
          ],
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 14),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Total Processing Fee', style: AppText.captionBold),
                          Text(
                            isFree ? 'No fee · Priority release' : 'PayPal or Cash after approval',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.caption,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      feeLabel,
                      style: AppText.pageTitle.copyWith(color: AppColors.primary),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: _submitting ? null : _submit,
                  child: _submitting
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.onDark),
                        )
                      : const Text('Submit Request'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
