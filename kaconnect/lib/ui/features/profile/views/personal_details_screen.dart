import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../data/repositories/app_controller.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common_widgets.dart';

class PersonalDetailsScreen extends StatelessWidget {
  const PersonalDetailsScreen({super.key, required this.controller});

  final AppController controller;

  void _copyValue(BuildContext context, {required String label, required String value}) {
    if (value.trim().isEmpty || value == 'Not set' || value == '-') return;
    HapticFeedback.lightImpact();
    Clipboard.setData(ClipboardData(text: value));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$label copied to clipboard.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = controller.user;
    final res = user?.resident;
    final hh = res?.household;

    final fullName = res?.fullName ?? user?.name ?? 'Verified Resident';
    final residentCode = (res?.residentCode ?? '').trim();
    final email = (user?.email ?? '').trim().isNotEmpty ? user!.email : 'Not set';
    final mobile = (res?.contactNumber ?? '').trim().isNotEmpty ? res!.contactNumber! : 'Not set';
    final address = (res?.address ?? '').trim().isNotEmpty ? res!.address : 'Not set';
    final gender = (res?.gender ?? '').trim().isNotEmpty ? res!.gender! : '-';
    final civilStatus = (res?.civilStatus ?? '').trim().isNotEmpty ? res!.civilStatus! : '-';
    final birthdate = _formatBirthdate(res?.birthdate);
    final householdNo = hh != null ? hh.householdNumber : 'Not linked';
    final isVoter = res?.isVoter ?? false;

    return Scaffold(
      appBar: const KayAnlogAppBar(title: 'Personal Details'),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Branded Deep Forest Identity Card (unified with Digital ID & Data Privacy)
            Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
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
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 26,
                        backgroundColor: AppColors.primary,
                        child: Text(
                          res?.initials ?? 'KA',
                          style: AppText.appBar.copyWith(color: AppColors.onDark),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'OFFICIAL RESIDENT PROFILE',
                              style: AppText.overline.copyWith(
                                color: AppColors.onDarkMuted,
                                letterSpacing: 0.75,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              fullName,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: AppText.appBar.copyWith(color: AppColors.onDark),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (residentCode.isNotEmpty)
                        Material(
                          color: AppColors.primary,
                          borderRadius: BorderRadius.circular(999),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(999),
                            onTap: () => _copyValue(
                              context,
                              label: 'Resident code',
                              value: residentCode,
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.verified_rounded,
                                    size: 14,
                                    color: AppColors.onDark,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    residentCode,
                                    style: AppText.badge.copyWith(
                                      color: AppColors.onDark,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                        decoration: BoxDecoration(
                          color: AppColors.primarySoft,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          isVoter ? 'Registered Voter' : 'Verified Resident',
                          style: AppText.badge.copyWith(
                            color: AppColors.primary,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 22),
            Text(
              'CONTACT INFORMATION',
              style: AppText.overline.copyWith(color: AppColors.muted, letterSpacing: 0.7),
            ),
            const SizedBox(height: 8),
            FigmaCard(
              child: Column(
                children: [
                  _ContactTile(
                    icon: Icons.mail_outline_rounded,
                    label: 'Email Address',
                    value: email,
                    onTap: () => _copyValue(context, label: 'Email address', value: email),
                  ),
                  const Divider(height: 1, indent: 64, color: AppColors.border),
                  _ContactTile(
                    icon: Icons.phone_in_talk_rounded,
                    label: 'Mobile Number',
                    value: mobile,
                    onTap: () => _copyValue(context, label: 'Mobile number', value: mobile),
                  ),
                  const Divider(height: 1, indent: 64, color: AppColors.border),
                  _ContactTile(
                    icon: Icons.location_on_outlined,
                    label: 'Home Address',
                    value: address,
                  ),
                ],
              ),
            ),

            const SizedBox(height: 22),
            Text(
              'PERSONAL & CENSUS RECORD',
              style: AppText.overline.copyWith(color: AppColors.muted, letterSpacing: 0.7),
            ),
            const SizedBox(height: 8),
            FigmaCard(
              child: Column(
                children: [
                  IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: _GridCell(label: 'Birthdate', value: birthdate),
                        ),
                        const VerticalDivider(width: 1, color: AppColors.border),
                        Expanded(
                          child: _GridCell(label: 'Gender', value: gender),
                        ),
                      ],
                    ),
                  ),
                  const Divider(height: 1, color: AppColors.border),
                  IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: _GridCell(label: 'Civil Status', value: civilStatus),
                        ),
                        const VerticalDivider(width: 1, color: AppColors.border),
                        Expanded(
                          child: _GridCell(label: 'Household No.', value: householdNo),
                        ),
                      ],
                    ),
                  ),
                  if (hh != null) ...[
                    const Divider(height: 1, color: AppColors.border),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
                      child: Row(
                        children: [
                          Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: AppColors.primarySoft,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(
                              Icons.home_work_outlined,
                              color: AppColors.primary,
                              size: 18,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text('Household Head', style: AppText.caption),
                                const SizedBox(height: 2),
                                Text(
                                  '${hh.householdHead} · ${hh.membersCount ?? 1} members',
                                  style: AppText.fieldLabel,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),

            const SizedBox(height: 18),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: EdgeInsets.only(top: 1),
                    child: Icon(Icons.info_outline_rounded, color: AppColors.hint, size: 16),
                  ),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Official census details are managed by Barangay Kay-Anlog staff. Tap your code, email, or mobile to copy, or visit the Barangay Hall for record updates.',
                      style: AppText.caption,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ContactTile extends StatelessWidget {
  const _ContactTile({
    required this.icon,
    required this.label,
    required this.value,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final String value;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: AppColors.primarySoft,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: AppColors.primary, size: 18),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: AppText.caption),
                  const SizedBox(height: 2),
                  Text(value, style: AppText.fieldLabel),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GridCell extends StatelessWidget {
  const _GridCell({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: AppText.caption),
          const SizedBox(height: 4),
          Text(
            value,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppText.fieldLabel,
          ),
        ],
      ),
    );
  }
}

String _formatBirthdate(String? raw) {
  if (raw == null || raw.trim().isEmpty) return '-';
  final parsed = DateTime.tryParse(raw.trim());
  if (parsed == null) return raw.trim();
  const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  return '${months[parsed.month - 1]} ${parsed.day}, ${parsed.year}';
}
