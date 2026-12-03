import 'package:material_ui/material_ui.dart';

import '../../../../data/repositories/app_controller.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common_widgets.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key, required this.controller});

  final AppController controller;

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _codeController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();
  bool _obscurePassword = true;
  bool _obscureConfirm = true;
  bool _submitting = false;
  String? _errorMessage;

  @override
  void dispose() {
    _codeController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _submitting = true;
      _errorMessage = null;
    });

    try {
      await widget.controller.register(
        registrationCode: _codeController.text,
        email: _emailController.text,
        password: _passwordController.text,
        passwordConfirmation: _confirmController.text,
      );
      if (mounted) {
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) {
        setState(() => _errorMessage = e.toString());
      }
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const KayAnlogAppBar(title: 'Create Verified Account'),
      body: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.primarySoft,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.primaryBorder),
                ),
                child: const Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.qr_code_2_rounded, color: AppColors.primary, size: 22),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Enter the 16-character Resident Registration Code issued by Barangay Kay-Anlog staff to link your account directly to your official resident profile.',
                        style: AppText.body,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              if (_errorMessage != null) ...[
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
                          _errorMessage!,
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
                textCapitalization: TextCapitalization.characters,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  hintText: 'XXXX-XXXX-XXXX-XXXX',
                  prefixIcon: Icon(Icons.key_rounded, size: 20, color: AppColors.muted),
                ),
                validator: (v) {
                  final cleaned = (v ?? '').replaceAll(RegExp(r'[-\s]'), '');
                  if (cleaned.length != 16) {
                    return 'Enter the 16-character code provided by barangay staff.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 14),
              const Text('Email Address *', style: AppText.fieldLabel),
              const SizedBox(height: 6),
              TextFormField(
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  hintText: 'juan.delacruz@email.com',
                  prefixIcon: Icon(Icons.mail_outline_rounded, size: 20, color: AppColors.muted),
                ),
                validator: (v) =>
                    (v == null || !v.contains('@')) ? 'Enter a valid email address.' : null,
              ),
              const SizedBox(height: 14),
              const Text('Password (min. 8 characters) *', style: AppText.fieldLabel),
              const SizedBox(height: 6),
              TextFormField(
                controller: _passwordController,
                obscureText: _obscurePassword,
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(
                  hintText: 'Create a strong password',
                  prefixIcon: const Icon(Icons.lock_outline_rounded, size: 20, color: AppColors.muted),
                  suffixIcon: TextButton(
                    onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                    style: TextButton.styleFrom(
                      minimumSize: const Size(60, 48),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                    ),
                    child: Text(
                      _obscurePassword ? 'Show' : 'Hide',
                      style: AppText.fieldLabel.copyWith(color: AppColors.primary),
                    ),
                  ),
                ),
                validator: (v) =>
                    (v == null || v.length < 8) ? 'Password must be at least 8 characters.' : null,
              ),
              const SizedBox(height: 14),
              const Text('Confirm Password *', style: AppText.fieldLabel),
              const SizedBox(height: 6),
              TextFormField(
                controller: _confirmController,
                obscureText: _obscureConfirm,
                textInputAction: TextInputAction.done,
                onFieldSubmitted: (_) => _submit(),
                decoration: InputDecoration(
                  hintText: 'Re-enter your password',
                  prefixIcon: const Icon(Icons.lock_reset_rounded, size: 20, color: AppColors.muted),
                  suffixIcon: TextButton(
                    onPressed: () => setState(() => _obscureConfirm = !_obscureConfirm),
                    style: TextButton.styleFrom(
                      minimumSize: const Size(60, 48),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                    ),
                    child: Text(
                      _obscureConfirm ? 'Show' : 'Hide',
                      style: AppText.fieldLabel.copyWith(color: AppColors.primary),
                    ),
                  ),
                ),
                validator: (v) =>
                    v != _passwordController.text ? 'Passwords do not match.' : null,
              ),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: _submitting ? null : _submit,
                child: _submitting
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2.2, color: AppColors.onDark),
                      )
                    : const Text('Verify & Create Account'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
