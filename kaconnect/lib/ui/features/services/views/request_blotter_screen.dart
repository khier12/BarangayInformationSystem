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
  });

  final AppController controller;
  final VoidCallback onGoToRequests;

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
                'Your blotter report has been recorded in the Barangay Kay-Anlog staff dashboard for review.',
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
    return Scaffold(
      appBar: const KayAnlogAppBar(title: 'File Blotter Request'),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_error != null) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.dangerSoft,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.dangerBorder),
                  ),
                  child: Text(_error!, style: AppText.captionBold.copyWith(color: AppColors.danger)),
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
                  prefixIcon: Icon(Icons.person_outline_rounded, size: 20),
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
                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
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
