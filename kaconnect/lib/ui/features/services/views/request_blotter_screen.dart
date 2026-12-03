import 'package:material_ui/material_ui.dart';

import '../../../../data/repositories/app_controller.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../confirmation/views/confirmation_screen.dart';

class RequestBlotterScreen extends StatefulWidget {
  const RequestBlotterScreen({
    super.key,
    required this.controller,
    required this.onGoToRequests,
    this.onGoToHome,
  });

  final AppController controller;
  final VoidCallback onGoToRequests;
  final VoidCallback? onGoToHome;

  @override
  State<RequestBlotterScreen> createState() => _RequestBlotterScreenState();
}

class _RequestBlotterScreenState extends State<RequestBlotterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _respondentController = TextEditingController();
  final _incidentController = TextEditingController();
  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _respondentController.dispose();
    _incidentController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _submitting = true;
      _error = null;
    });

    try {
      final created = await widget.controller.submitBlotterRequest(
        respondent: _respondentController.text.trim(),
        incident: _incidentController.text.trim(),
      );
      if (!mounted) return;
      final resident = widget.controller.user?.resident;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => ConfirmationScreen(
            title: 'Blotter Submitted!',
            subtitle:
                'Your blotter report has been logged with Barangay Kay-Anlog for staff verification and mediation scheduling.',
            referenceNumber: created.referenceNumber,
            itemTitle: created.title,
            residentName: resident?.fullName ?? widget.controller.user?.name ?? 'Resident',
            statusLabel: created.status,
            qrPayload: created.qrPayload,
            details: [
              ('Respondent', created.respondent ?? 'Unknown'),
              ('Incident Date', created.incidentDate ?? 'Today'),
              ('Filing Fee', 'Free'),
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
    final resident = widget.controller.user?.resident;

    return Scaffold(
      appBar: const KayAnlogAppBar(title: 'File Blotter Request'),
      body: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Lupon Mediation Info Banner
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.amberSoft,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.amber.withValues(alpha: 0.4)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.gavel_rounded, color: AppColors.amberDark, size: 20),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Lupon Tagapamayapa · Free Filing',
                            style: AppText.fieldLabel.copyWith(color: AppColors.amberDark),
                          ),
                          const SizedBox(height: 2),
                          const Text(
                            'Barangay staff will verify your filing and schedule an official mediation session at the Barangay Hall.',
                            style: AppText.caption,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // Verified Complainant Card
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
                      'Complainant: ${resident?.fullName ?? widget.controller.user?.name ?? ''}',
                      style: AppText.cardTitle,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${resident?.residentCode ?? 'Verified'} · ${resident?.address ?? 'Barangay Kay-Anlog'}',
                      style: AppText.caption.copyWith(color: AppColors.primary, fontWeight: FontWeight.w600),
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
              const Text('Respondent Name (Optional)', style: AppText.fieldLabel),
              const SizedBox(height: 6),
              TextFormField(
                controller: _respondentController,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  hintText: 'Leave blank if unknown',
                  prefixIcon: Icon(Icons.person_outline_rounded, size: 20, color: AppColors.muted),
                ),
              ),
              const SizedBox(height: 16),
              const Text('Incident Details *', style: AppText.fieldLabel),
              const SizedBox(height: 6),
              TextFormField(
                controller: _incidentController,
                maxLines: 5,
                decoration: const InputDecoration(
                  hintText: 'Describe what happened, date/time, and parties involved (min. 10 characters)...',
                ),
                validator: (v) {
                  if (v == null || v.trim().length < 10) {
                    return 'Please provide at least 10 characters describing the incident.';
                  }
                  return null;
                },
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
                              child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.onDark),
                            )
                          : const Text('Submit Blotter'),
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
