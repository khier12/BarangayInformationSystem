import 'package:material_ui/material_ui.dart';

import '../../../../data/repositories/app_controller.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common_widgets.dart';

class ChangePasswordScreen extends StatefulWidget {
  const ChangePasswordScreen({super.key, required this.controller});

  final AppController controller;

  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  final _currentCtrl = TextEditingController();
  final _newCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();

  String? _error;
  bool _saving = false;
  bool _obscureCurrent = true;
  bool _obscureNew = true;
  bool _obscureConfirm = true;

  @override
  void dispose() {
    _currentCtrl.dispose();
    _newCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  bool get _hasMinLength => _newCtrl.text.length >= 8;

  bool get _matchesConfirm => _newCtrl.text.isNotEmpty && _newCtrl.text == _confirmCtrl.text;

  Future<void> _submit() async {
    if (_saving) return;

    final current = _currentCtrl.text;
    final next = _newCtrl.text;
    final confirm = _confirmCtrl.text;

    if (current.isEmpty) {
      setState(() => _error = 'Please enter your current password.');
      return;
    }
    if (next.length < 8) {
      setState(() => _error = 'New password must be at least 8 characters long.');
      return;
    }
    if (next == current) {
      setState(() => _error = 'Choose a new password different from your current password.');
      return;
    }
    if (next != confirm) {
      setState(() => _error = 'The new password and confirmation do not match.');
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      final msg = await widget.controller.updatePassword(
        currentPassword: current,
        password: next,
        passwordConfirmation: confirm,
      );
      if (mounted) {
        Navigator.of(context).pop(msg);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _error = e.toString());
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_saving,
      child: Scaffold(
        appBar: const KayAnlogAppBar(title: 'Change Password'),
        body: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Deep Forest Security Banner (unified with Data Privacy & Digital ID)
              Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [AppColors.deepForest, AppColors.primaryDark],
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.deepForest.withValues(alpha: 0.14),
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: AppColors.primary,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.lock_reset_rounded,
                        color: AppColors.onDark,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'ACCOUNT SECURITY',
                            style: AppText.overline.copyWith(
                              color: AppColors.onDarkMuted,
                              letterSpacing: 0.75,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Update your password',
                            style: AppText.cardTitle.copyWith(color: AppColors.onDark),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Use at least 8 characters to keep your resident account protected.',
                            style: AppText.caption.copyWith(color: AppColors.onDarkSubtle),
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
                      const Padding(
                        padding: EdgeInsets.only(top: 1),
                        child: Icon(Icons.error_outline_rounded, color: AppColors.danger, size: 18),
                      ),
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
                const SizedBox(height: 16),
              ],

              FigmaCard(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text('Current Password', style: AppText.fieldLabel),
                    const SizedBox(height: 7),
                    TextField(
                      controller: _currentCtrl,
                      enabled: !_saving,
                      obscureText: _obscureCurrent,
                      autofillHints: const [AutofillHints.password],
                      textInputAction: TextInputAction.next,
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        hintText: 'Enter your current password',
                        prefixIcon: const Icon(Icons.lock_outline_rounded, size: 19, color: AppColors.muted),
                        suffixIcon: IconButton(
                          tooltip: _obscureCurrent ? 'Show password' : 'Hide password',
                          onPressed: () => setState(() => _obscureCurrent = !_obscureCurrent),
                          icon: Icon(
                            _obscureCurrent ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                            size: 20,
                            color: AppColors.muted,
                          ),
                        ),
                      ),
                    ),

                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 16),
                      child: Divider(height: 1, color: AppColors.border),
                    ),

                    const Text('New Password', style: AppText.fieldLabel),
                    const SizedBox(height: 7),
                    TextField(
                      controller: _newCtrl,
                      enabled: !_saving,
                      obscureText: _obscureNew,
                      autofillHints: const [AutofillHints.newPassword],
                      textInputAction: TextInputAction.next,
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        hintText: 'Enter a new password',
                        prefixIcon: const Icon(Icons.lock_outline_rounded, size: 19, color: AppColors.muted),
                        suffixIcon: IconButton(
                          tooltip: _obscureNew ? 'Show password' : 'Hide password',
                          onPressed: () => setState(() => _obscureNew = !_obscureNew),
                          icon: Icon(
                            _obscureNew ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                            size: 20,
                            color: AppColors.muted,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),

                    const Text('Confirm New Password', style: AppText.fieldLabel),
                    const SizedBox(height: 7),
                    TextField(
                      controller: _confirmCtrl,
                      enabled: !_saving,
                      obscureText: _obscureConfirm,
                      autofillHints: const [AutofillHints.newPassword],
                      textInputAction: TextInputAction.done,
                      onChanged: (_) => setState(() {}),
                      onSubmitted: (_) => _submit(),
                      decoration: InputDecoration(
                        hintText: 'Re-enter your new password',
                        prefixIcon: const Icon(Icons.lock_outline_rounded, size: 19, color: AppColors.muted),
                        suffixIcon: IconButton(
                          tooltip: _obscureConfirm ? 'Show password' : 'Hide password',
                          onPressed: () => setState(() => _obscureConfirm = !_obscureConfirm),
                          icon: Icon(
                            _obscureConfirm ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                            size: 20,
                            color: AppColors.muted,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),

                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _RuleChip(label: '8+ characters', satisfied: _hasMinLength),
                        _RuleChip(label: 'Passwords match', satisfied: _matchesConfirm),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 20),
              FilledButton(
                onPressed: _saving ? null : _submit,
                child: _saving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.onDark,
                        ),
                      )
                    : const Text('Save New Password'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RuleChip extends StatelessWidget {
  const _RuleChip({required this.label, required this.satisfied});

  final String label;
  final bool satisfied;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: satisfied ? AppColors.primarySoft : AppColors.surfaceMuted,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: satisfied ? AppColors.primaryBorder : AppColors.border,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            satisfied ? Icons.check_circle_rounded : Icons.check_circle_outline_rounded,
            size: 14,
            color: satisfied ? AppColors.primary : AppColors.hint,
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: AppText.badge.copyWith(
              color: satisfied ? AppColors.primary : AppColors.muted,
              fontWeight: satisfied ? FontWeight.w700 : FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
