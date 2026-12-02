import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../../data/repositories/app_controller.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common_widgets.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key, required this.controller});

  final AppController controller;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  bool _alertsEnabled = true;

  void _showDigitalIdQr(BuildContext context) {
    final user = widget.controller.user;
    final res = user?.resident;
    if (res == null) return;

    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        contentPadding: const EdgeInsets.all(20),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                BrandSeal(size: 32),
                SizedBox(width: 8),
                Text(
                  'DIGITAL RESIDENT ID',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.8,
                    color: AppColors.deepForest,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.border),
              ),
              child: QrImageView(
                data: 'KAY-ANLOG-ID|${res.residentCode}|${res.fullName}|HH:${res.household?.householdNumber ?? 'N/A'}',
                size: 180,
                eyeStyle: const QrEyeStyle(eyeShape: QrEyeShape.square, color: AppColors.deepForest),
                dataModuleStyle:
                    const QrDataModuleStyle(dataModuleShape: QrDataModuleShape.square, color: AppColors.deepForest),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              res.fullName,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.ink),
            ),
            const SizedBox(height: 2),
            Text(
              '${res.residentCode} · ${res.isVoter ? 'Registered Voter' : 'Verified Resident'}',
              style: const TextStyle(fontSize: 12, color: AppColors.primary, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Text(
              res.address,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 11.5, color: AppColors.muted),
            ),
          ],
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Done'),
          ),
        ],
      ),
    );
  }

  void _showPersonalDetails(BuildContext context) {
    final user = widget.controller.user;
    final res = user?.resident;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Personal Details & Contact', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
            const SizedBox(height: 14),
            _infoRow('Full Name', res?.fullName ?? user?.name ?? '-'),
            _infoRow('Resident Code', res?.residentCode ?? '-'),
            _infoRow('Email', user?.email ?? '-'),
            _infoRow('Mobile Number', res?.contactNumber ?? 'Not set'),
            _infoRow('Address', res?.address ?? '-'),
            _infoRow('Gender / Civil Status', '${res?.gender ?? '-'} · ${res?.civilStatus ?? '-'}'),
            _infoRow('Birthdate', res?.birthdate ?? '-'),
            _infoRow('Voter Status', (res?.isVoter ?? false) ? 'Registered Voter' : 'Non-Voter'),
          ],
        ),
      ),
    );
  }

  void _showChangePasswordDialog(BuildContext context) {
    final currentCtrl = TextEditingController();
    final newCtrl = TextEditingController();
    final confirmCtrl = TextEditingController();
    String? error;
    bool saving = false;

    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: const Text('Change Account Password', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (error != null) ...[
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(color: AppColors.dangerSoft, borderRadius: BorderRadius.circular(10)),
                    child: Text(error!, style: const TextStyle(color: AppColors.danger, fontSize: 12)),
                  ),
                  const SizedBox(height: 10),
                ],
                TextField(
                  controller: currentCtrl,
                  obscureText: true,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(labelText: 'Current Password'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: newCtrl,
                  obscureText: true,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(labelText: 'New Password (min. 8 chars)'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: confirmCtrl,
                  obscureText: true,
                  textInputAction: TextInputAction.done,
                  decoration: const InputDecoration(labelText: 'Confirm New Password'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Cancel')),
            FilledButton(
              onPressed: saving
                  ? null
                  : () async {
                      setState(() {
                        saving = true;
                        error = null;
                      });
                      try {
                        final msg = await widget.controller.updatePassword(
                          currentPassword: currentCtrl.text,
                          password: newCtrl.text,
                          passwordConfirmation: confirmCtrl.text,
                        );
                        if (ctx.mounted) {
                          Navigator.of(ctx).pop();
                          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
                        }
                      } catch (e) {
                        setState(() => error = e.toString());
                      } finally {
                        if (ctx.mounted) setState(() => saving = false);
                      }
                    },
              child: saving
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : const Text('Update Password'),
            ),
          ],
        ),
      ),
    );
  }

  void _showPrivacyModal(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text('Data Privacy (RA 10173)', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
        content: const Text(
          'Barangay Kay-Anlog processes your resident profile, certificate requests, and incident reports solely for official barangay civic services under the Philippine Data Privacy Act of 2012 (Republic Act No. 10173).',
          style: TextStyle(fontSize: 13, height: 1.45, color: AppColors.muted),
        ),
        actions: [
          FilledButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Understood')),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.controller.user;
    final res = user?.resident;
    final hh = res?.household;

    return Scaffold(
      appBar: const KayAnlogAppBar(
        title: 'My Profile & Digital ID',
        showBackButton: false,
      ),
      body: RefreshIndicator(
        color: AppColors.primary,
        onRefresh: () => widget.controller.refreshAll(),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
          children: [
            // Deep Forest Verified Digital Resident ID Card (1:1 match to Screens/09)
            InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: () => _showDigitalIdQr(context),
              child: Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: AppColors.deepForest,
                  borderRadius: BorderRadius.circular(18),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.deepForest.withValues(alpha: 0.2),
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'BARANGAY KAY-ANLOG DIGITAL ID',
                          style: TextStyle(
                            color: Color(0xFFB5D1C5),
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.8,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 4),
                          decoration: BoxDecoration(
                            color: AppColors.primarySoft,
                            borderRadius: BorderRadius.circular(99),
                          ),
                          child: const Text(
                            'Verified',
                            style: TextStyle(
                              color: AppColors.primary,
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        CircleAvatar(
                          radius: 28,
                          backgroundColor: AppColors.primary,
                          child: Text(
                            res?.initials ?? 'KA',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                res?.fullName ?? user?.name ?? 'Verified Resident',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.2,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                '${res?.residentCode ?? 'RES-VERIFIED'} · ${(res?.isVoter ?? false) ? 'Registered Voter' : 'Resident'}',
                                style: const TextStyle(color: Color(0xFFC5DDD2), fontSize: 12),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                res?.address ?? 'Barangay Kay-Anlog, Calamba City',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(color: Color(0xFF9AC5B4), fontSize: 11.5),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 14),

            // Household Record Card (1:1 match to Screens/09)
            FigmaCard(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          hh != null ? 'Household ${hh.householdNumber}' : 'Household Record',
                          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: AppColors.ink),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          hh != null
                              ? '${hh.membersCount ?? 1} registered family members · Head: ${hh.householdHead}'
                              : 'Linked to Barangay Kay-Anlog census',
                          style: const TextStyle(fontSize: 12, color: AppColors.muted),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  const StatusBadge(label: 'Active', tone: StatusTone.info),
                ],
              ),
            ),

            const SizedBox(height: 20),
            const Text(
              'Account & Preferences',
              style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: AppColors.ink, letterSpacing: -0.2),
            ),
            const SizedBox(height: 10),

            // Clean Minimal Grouped Preferences Card (1:1 match to Screens/09)
            FigmaCard(
              child: Column(
                children: [
                  _cleanMenuRow(
                    title: 'Personal Details & Contact',
                    subtitle: res?.contactNumber ?? user?.email ?? '',
                    onTap: () => _showPersonalDetails(context),
                  ),
                  const Divider(height: 1, color: AppColors.border),
                  _cleanMenuRow(
                    title: 'SMS & Push Request Alerts',
                    subtitle: _alertsEnabled ? 'Enabled' : 'Paused',
                    onTap: () {
                      setState(() => _alertsEnabled = !_alertsEnabled);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            _alertsEnabled ? 'Request alerts enabled.' : 'Request alerts paused.',
                          ),
                        ),
                      );
                    },
                  ),
                  const Divider(height: 1, color: AppColors.border),
                  _cleanMenuRow(
                    title: 'Change Account Password',
                    subtitle: 'Synced with web portal sign-in',
                    onTap: () => _showChangePasswordDialog(context),
                  ),
                  const Divider(height: 1, color: AppColors.border),
                  _cleanMenuRow(
                    title: 'Data Privacy (RA 10173)',
                    subtitle: 'View Policy',
                    onTap: () => _showPrivacyModal(context),
                  ),
                  const Divider(height: 1, color: AppColors.border),
                  _cleanMenuRow(
                    title: 'Server Connection',
                    subtitle: widget.controller.baseUrl,
                    onTap: () => showServerConfigDialog(context, widget.controller),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            // Soft-pink centered Sign Out button (1:1 match to Screens/09)
            SizedBox(
              height: 52,
              child: OutlinedButton(
                onPressed: () => widget.controller.logout(),
                style: OutlinedButton.styleFrom(
                  backgroundColor: AppColors.dangerSoft,
                  foregroundColor: AppColors.danger,
                  side: const BorderSide(color: Color(0xFFF3C4C2)),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
                ),
                child: const Text(
                  'Sign Out of Account',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Widget _cleanMenuRow({
  required String title,
  required String subtitle,
  required VoidCallback onTap,
}) {
  return InkWell(
    onTap: onTap,
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 60),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: AppColors.ink),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12, color: AppColors.muted),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: AppColors.muted, size: 22),
          ],
        ),
      ),
    ),
  );
}

Widget _infoRow(String label, String value) {
  return Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: const TextStyle(fontSize: 12.5, color: AppColors.muted)),
        const SizedBox(width: 14),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.ink),
          ),
        ),
      ],
    ),
  );
}
