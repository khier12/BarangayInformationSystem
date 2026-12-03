import 'package:material_ui/material_ui.dart';

import '../../../../data/repositories/app_controller.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common_widgets.dart';

class VerifyResidentScreen extends StatefulWidget {
  const VerifyResidentScreen({super.key, required this.controller});

  final AppController controller;

  @override
  State<VerifyResidentScreen> createState() => _VerifyResidentScreenState();
}

class _VerifyResidentScreenState extends State<VerifyResidentScreen> {
  final _formKey = GlobalKey<FormState>();
  final _codeController = TextEditingController();
  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  Future<void> _verify() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await widget.controller.verifyResident(_codeController.text.trim());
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

  Future<void> _confirmSignOut() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text('Sign Out?', style: AppText.section),
        content: const Text(
          'You will be returned to the sign-in screen. You can sign back in anytime to link your resident record.',
          style: AppText.bodyMuted,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            child: const Text('Sign Out'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await widget.controller.logout();
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.controller.user;
    return Scaffold(
      appBar: KayAnlogAppBar(
        title: 'Verify Resident Profile',
        showBackButton: false,
        actions: [
          TextButton(
            onPressed: _submitting ? null : _confirmSignOut,
            child: Text(
              'Sign Out',
              style: AppText.fieldLabel.copyWith(color: AppColors.danger),
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.all(24),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Center(child: BrandSeal(size: 68)),
              const SizedBox(height: 16),
              Text(
                'Welcome, ${user?.name ?? 'Resident'}',
                textAlign: TextAlign.center,
                style: AppText.pageTitle,
              ),
              const SizedBox(height: 8),
              const Text(
                'Your account is not yet linked to a Barangay Kay-Anlog resident record. Enter the 16-character registration code issued by barangay staff to unlock mobile services.',
                textAlign: TextAlign.center,
                style: AppText.bodyMuted,
              ),
              const SizedBox(height: 22),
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
              const Text('16-Character Registration Code *', style: AppText.fieldLabel),
              const SizedBox(height: 6),
              TextFormField(
                controller: _codeController,
                autofocus: true,
                textCapitalization: TextCapitalization.characters,
                textInputAction: TextInputAction.done,
                onFieldSubmitted: (_) => _verify(),
                decoration: const InputDecoration(
                  hintText: 'XXXX-XXXX-XXXX-XXXX',
                  prefixIcon: Icon(Icons.verified_outlined, size: 20, color: AppColors.muted),
                ),
                validator: (v) {
                  final cleaned = (v ?? '').replaceAll(RegExp(r'[-\s]'), '');
                  if (cleaned.length != 16) {
                    return 'Enter the 16-character registration code provided by barangay staff.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 18),
              FilledButton(
                onPressed: _submitting ? null : _verify,
                child: _submitting
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.onDark),
                      )
                    : const Text('Link Resident Record'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
