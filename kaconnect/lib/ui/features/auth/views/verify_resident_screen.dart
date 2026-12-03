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
  final _codeController = TextEditingController();
  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  Future<void> _verify() async {
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await widget.controller.verifyResident(_codeController.text);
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
    final user = widget.controller.user;
    return Scaffold(
      appBar: KayAnlogAppBar(
        title: 'Verify Resident Profile',
        showBackButton: false,
        actions: [
          TextButton(
            onPressed: widget.controller.logout,
            child: const Text('Sign Out', style: TextStyle(color: AppColors.danger, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
      body: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.all(24),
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
                child: Text(
                  _error!,
                  style: AppText.captionBold.copyWith(color: AppColors.danger),
                ),
              ),
              const SizedBox(height: 14),
            ],
            TextField(
              controller: _codeController,
              autofocus: true,
              textCapitalization: TextCapitalization.characters,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _verify(),
              decoration: const InputDecoration(
                labelText: '16-Character Registration Code',
                hintText: 'XXXX-XXXX-XXXX-XXXX',
                prefixIcon: Icon(Icons.verified_outlined),
              ),
            ),
            const SizedBox(height: 18),
            FilledButton(
              onPressed: _submitting ? null : _verify,
              child: _submitting
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : const Text('Link Resident Record'),
            ),
          ],
        ),
      ),
    );
  }
}
