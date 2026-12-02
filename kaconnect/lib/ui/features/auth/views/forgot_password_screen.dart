import 'package:material_ui/material_ui.dart';

import '../../../../data/repositories/app_controller.dart';
import '../../../core/theme/app_theme.dart';

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({
    super.key,
    required this.controller,
    this.initialEmail,
  });

  final AppController controller;
  final String? initialEmail;

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _emailFormKey = GlobalKey<FormState>();
  final _resetFormKey = GlobalKey<FormState>();

  late final TextEditingController _emailController;
  final _tokenController = TextEditingController();
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  bool _sendingLink = false;
  bool _resetting = false;
  bool _showResetPanel = false;
  bool _obscureNew = true;
  String? _statusMessage;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _emailController = TextEditingController(text: widget.initialEmail ?? '');
  }

  @override
  void dispose() {
    _emailController.dispose();
    _tokenController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  String _extractToken(String rawInput) {
    final trimmed = rawInput.trim();
    final match = RegExp(r'/reset-password/([^/?#\s]+)').firstMatch(trimmed);
    if (match != null && match.group(1) != null) {
      return Uri.decodeComponent(match.group(1)!);
    }
    return trimmed;
  }

  Future<void> _sendResetLink() async {
    if (!(_emailFormKey.currentState?.validate() ?? false)) return;
    setState(() {
      _sendingLink = true;
      _errorMessage = null;
      _statusMessage = null;
    });

    try {
      final msg = await widget.controller.requestPasswordReset(_emailController.text.trim());
      if (!mounted) return;
      setState(() {
        _statusMessage = msg;
        _showResetPanel = true;
      });
    } catch (e) {
      if (mounted) {
        setState(() => _errorMessage = e.toString());
      }
    } finally {
      if (mounted) setState(() => _sendingLink = false);
    }
  }

  Future<void> _completeReset() async {
    if (!(_resetFormKey.currentState?.validate() ?? false)) return;
    setState(() {
      _resetting = true;
      _errorMessage = null;
    });

    try {
      final msg = await widget.controller.resetPassword(
        email: _emailController.text.trim(),
        token: _extractToken(_tokenController.text),
        password: _newPasswordController.text,
        passwordConfirmation: _confirmPasswordController.text,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg), backgroundColor: AppColors.primary),
      );
      Navigator.of(context).pop();
    } catch (e) {
      if (mounted) {
        setState(() => _errorMessage = e.toString());
      }
    } finally {
      if (mounted) setState(() => _resetting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Forgot Password')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.primarySoft,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFCDE6D6)),
              ),
              child: const Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.mark_email_read_outlined, color: AppColors.primary, size: 22),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Enter your registered email address and we will send a password reset link via Barangay Kay-Anlog mail. You can open the link in your email or paste it below to reset inside the app.',
                      style: TextStyle(color: AppColors.ink, fontSize: 12.5, height: 1.4),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),

            if (_statusMessage != null) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.primarySoft,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.primary.withValues(alpha: 0.35)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.check_circle_rounded, color: AppColors.primary, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _statusMessage!,
                        style: const TextStyle(
                          color: AppColors.primary,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
            ],

            if (_errorMessage != null) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.dangerSoft,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.danger.withValues(alpha: 0.3)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.error_outline_rounded, color: AppColors.danger, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _errorMessage!,
                        style: const TextStyle(
                          color: AppColors.danger,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
            ],

            // Step 1: Request Reset Link
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Form(
                  key: _emailFormKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'Step 1 · Send Reset Link',
                        style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: AppColors.ink),
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'Registered Email Address *',
                        style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 6),
                      TextFormField(
                        controller: _emailController,
                        keyboardType: TextInputType.emailAddress,
                        decoration: const InputDecoration(
                          hintText: 'resident@example.com',
                          prefixIcon: Icon(Icons.mail_outline_rounded, size: 20, color: AppColors.muted),
                        ),
                        validator: (v) {
                          if (v == null || v.trim().isEmpty || !v.contains('@')) {
                            return 'Enter your registered email address.';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 14),
                      FilledButton(
                        onPressed: _sendingLink ? null : _sendResetLink,
                        child: _sendingLink
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                              )
                            : const Text('Send Reset Link'),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            const SizedBox(height: 12),

            TextButton.icon(
              onPressed: () => setState(() => _showResetPanel = !_showResetPanel),
              icon: Icon(
                _showResetPanel ? Icons.expand_less_rounded : Icons.vpn_key_outlined,
                color: AppColors.primary,
                size: 18,
              ),
              label: Text(
                _showResetPanel ? 'Hide In-App Token Reset' : 'Already received a reset link or token?',
                style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.w700, fontSize: 13),
              ),
            ),

            // Step 2: Optional In-App Reset via Token / Reset Link
            if (_showResetPanel) ...[
              const SizedBox(height: 6),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Form(
                    key: _resetFormKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text(
                          'Step 2 · Reset Password In-App',
                          style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: AppColors.ink),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Paste the reset link or token from your email along with your new password.',
                          style: TextStyle(fontSize: 12, color: AppColors.muted),
                        ),
                        const SizedBox(height: 12),
                        const Text('Reset Link or Token *', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                        const SizedBox(height: 6),
                        TextFormField(
                          controller: _tokenController,
                          decoration: const InputDecoration(
                            hintText: 'Paste reset token or full email link',
                            prefixIcon: Icon(Icons.key_rounded, size: 20, color: AppColors.muted),
                          ),
                          validator: (v) =>
                              (v == null || v.trim().isEmpty) ? 'Paste the reset token or link from your email.' : null,
                        ),
                        const SizedBox(height: 12),
                        const Text('New Password (min. 8 chars) *', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                        const SizedBox(height: 6),
                        TextFormField(
                          controller: _newPasswordController,
                          obscureText: _obscureNew,
                          decoration: InputDecoration(
                            hintText: 'Create a new password',
                            prefixIcon: const Icon(Icons.lock_outline_rounded, size: 20, color: AppColors.muted),
                            suffixIcon: TextButton(
                              onPressed: () => setState(() => _obscureNew = !_obscureNew),
                              child: Text(
                                _obscureNew ? 'Show' : 'Hide',
                                style: const TextStyle(color: AppColors.primary, fontSize: 12, fontWeight: FontWeight.w700),
                              ),
                            ),
                          ),
                          validator: (v) =>
                              (v == null || v.length < 8) ? 'Password must be at least 8 characters.' : null,
                        ),
                        const SizedBox(height: 12),
                        const Text('Confirm New Password *', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                        const SizedBox(height: 6),
                        TextFormField(
                          controller: _confirmPasswordController,
                          obscureText: _obscureNew,
                          decoration: const InputDecoration(
                            hintText: 'Re-enter new password',
                            prefixIcon: Icon(Icons.lock_reset_rounded, size: 20, color: AppColors.muted),
                          ),
                          validator: (v) =>
                              v != _newPasswordController.text ? 'Passwords do not match.' : null,
                        ),
                        const SizedBox(height: 16),
                        FilledButton(
                          onPressed: _resetting ? null : _completeReset,
                          child: _resetting
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                )
                              : const Text('Reset Password'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
