import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../../data/models/models.dart';
import '../../../../data/repositories/app_controller.dart';
import '../../../../data/services/app_version.dart';
import '../../../../data/services/ota_patch_service.dart';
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
  bool _checkingUpdate = false;
  int? _patchNumber;

  @override
  void initState() {
    super.initState();
    _loadPatchNumber();
  }

  Future<void> _loadPatchNumber() async {
    final patch = await OtaPatchService.readCurrentPatchNumber();
    if (mounted && patch != null) {
      setState(() => _patchNumber = patch);
    }
  }

  Future<void> _checkForUpdates(BuildContext context) async {
    if (_checkingUpdate) return;
    setState(() => _checkingUpdate = true);
    AppVersionInfo? info;
    OtaCheckResult otaResult = OtaCheckResult.unavailable;
    try {
      info = await widget.controller.checkAppUpdate();
      if (!info.hasUpdate) {
        otaResult = await OtaPatchService.checkAndDownloadPatch();
      }
    } catch (_) {
      otaResult = await OtaPatchService.checkAndDownloadPatch();
      if (otaResult == OtaCheckResult.unavailable) {
        if (mounted) setState(() => _checkingUpdate = false);
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Could not check for updates right now. Please try again.'),
            ),
          );
        }
        return;
      }
    }

    if (mounted) setState(() => _checkingUpdate = false);
    if (!context.mounted) return;

    if (info != null && info.hasUpdate) {
      await showAppUpdateDialog(context, info);
    } else if (otaResult == OtaCheckResult.restartRequired) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Instant update downloaded! Close and reopen Kay-Anlog Connect to apply.'),
          duration: Duration(seconds: 5),
        ),
      );
    } else {
      final versionText = _patchNumber != null
          ? '${AppVersionConfig.displayLabel} · Patch #$_patchNumber'
          : AppVersionConfig.displayLabel;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('You are on the latest version ($versionText).'),
        ),
      );
    }
  }

  void _showDigitalIdQr(BuildContext context) {
    final user = widget.controller.user;
    final res = user?.resident;
    if (res == null) return;

    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: AppColors.surface,
        insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        clipBehavior: Clip.antiAlias,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 340),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Deep Forest Header Strip
                Container(
                  color: AppColors.deepForest,
                  padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
                  child: Row(
                    children: [
                      const BrandSeal(size: 40),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'DIGITAL RESIDENT ID',
                              style: AppText.overline.copyWith(
                                color: AppColors.onDarkMuted,
                                letterSpacing: 0.8,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Barangay Kay-Anlog',
                              style: AppText.cardTitle.copyWith(color: AppColors.onDark),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppColors.primarySoft,
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: Text(
                          'Verified',
                          style: AppText.badge.copyWith(
                            color: AppColors.primary,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: SizedBox(
                          width: 184,
                          height: 184,
                          child: QrImageView(
                            data:
                                'KAY-ANLOG-ID|${res.residentCode}|${res.fullName}|HH:${res.household?.householdNumber ?? 'N/A'}',
                            size: 184,
                            eyeStyle: const QrEyeStyle(
                              eyeShape: QrEyeShape.square,
                              color: AppColors.deepForest,
                            ),
                            dataModuleStyle: const QrDataModuleStyle(
                              dataModuleShape: QrDataModuleShape.square,
                              color: AppColors.deepForest,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        res.fullName,
                        textAlign: TextAlign.center,
                        style: AppText.appBar,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${res.residentCode} · ${res.isVoter ? 'Registered Voter' : 'Verified Resident'}',
                        textAlign: TextAlign.center,
                        style: AppText.captionBold.copyWith(color: AppColors.primary),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        res.address,
                        textAlign: TextAlign.center,
                        style: AppText.caption,
                      ),
                      if (res.household != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          'Household ${res.household!.householdNumber}',
                          textAlign: TextAlign.center,
                          style: AppText.caption,
                        ),
                      ],
                      const SizedBox(height: 18),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton(
                          onPressed: () => Navigator.of(ctx).pop(),
                          child: const Text('Done'),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showPersonalDetails(BuildContext context) {
    final user = widget.controller.user;
    final res = user?.resident;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (ctx) => SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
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
              const Text('Personal Details & Contact', style: AppText.appBar),
              const SizedBox(height: 14),
              FigmaCard(
                padding: const EdgeInsets.all(15),
                child: Column(
                  children: [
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
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('Done'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showChangePasswordDialog(BuildContext context) async {
    final currentCtrl = TextEditingController();
    final newCtrl = TextEditingController();
    final confirmCtrl = TextEditingController();
    String? error;
    bool saving = false;
    bool obscureCurrent = true;
    bool obscureNew = true;
    bool obscureConfirm = true;

    try {
      await showDialog<void>(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setState) => AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
            title: const Text('Change Account Password', style: AppText.section),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (error != null) ...[
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppColors.dangerSoft,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppColors.dangerBorder),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(Icons.error_outline_rounded, color: AppColors.danger, size: 16),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(error!, style: AppText.caption.copyWith(color: AppColors.danger)),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  TextField(
                    controller: currentCtrl,
                    obscureText: obscureCurrent,
                    textInputAction: TextInputAction.next,
                    decoration: InputDecoration(
                      labelText: 'Current Password',
                      suffixIcon: IconButton(
                        tooltip: obscureCurrent ? 'Show password' : 'Hide password',
                        onPressed: () => setState(() => obscureCurrent = !obscureCurrent),
                        icon: Icon(
                          obscureCurrent ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                          size: 20,
                          color: AppColors.muted,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: newCtrl,
                    obscureText: obscureNew,
                    textInputAction: TextInputAction.next,
                    decoration: InputDecoration(
                      labelText: 'New Password (min. 8 chars)',
                      suffixIcon: IconButton(
                        tooltip: obscureNew ? 'Show password' : 'Hide password',
                        onPressed: () => setState(() => obscureNew = !obscureNew),
                        icon: Icon(
                          obscureNew ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                          size: 20,
                          color: AppColors.muted,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: confirmCtrl,
                    obscureText: obscureConfirm,
                    textInputAction: TextInputAction.done,
                    decoration: InputDecoration(
                      labelText: 'Confirm New Password',
                      suffixIcon: IconButton(
                        tooltip: obscureConfirm ? 'Show password' : 'Hide password',
                        onPressed: () => setState(() => obscureConfirm = !obscureConfirm),
                        icon: Icon(
                          obscureConfirm ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                          size: 20,
                          color: AppColors.muted,
                        ),
                      ),
                    ),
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
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
                            }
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
                        child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.onDark),
                      )
                    : const Text('Update Password'),
              ),
            ],
          ),
        ),
      );
    } finally {
      currentCtrl.dispose();
      newCtrl.dispose();
      confirmCtrl.dispose();
    }
  }

  Future<void> _confirmSignOut(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text('Sign Out of Account?', style: AppText.section),
        content: const Text(
          'You will need to sign in again to access your Digital Resident ID, certificate requests, and incident reports.',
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

  void _showPrivacyModal(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text('Data Privacy (RA 10173)', style: AppText.section),
        content: const Text(
          'Barangay Kay-Anlog processes your resident profile, certificate requests, and incident reports solely for official barangay civic services under the Philippine Data Privacy Act of 2012 (Republic Act No. 10173).',
          style: AppText.bodyMuted,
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
    final latestVersion = widget.controller.latestVersionInfo;

    return Scaffold(
      body: RefreshIndicator(
        color: AppColors.primary,
        onRefresh: () => widget.controller.refreshAll(),
        child: ListView(
          padding: const EdgeInsets.only(bottom: 28),
          children: [
            // Single Unified Deep Forest Rounded Hero Header = Official Digital Resident ID
            // (30% secondary brand surface, zero nested dark box, single QR action button)
            BrandHeroHeader(
              bottomPadding: 22,
              onTap: () => _showDigitalIdQr(context),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Row(
                          children: [
                            const BrandSeal(size: 24),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                'BARANGAY KAY-ANLOG DIGITAL ID',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppText.overline.copyWith(
                                  color: AppColors.onDarkMuted,
                                  letterSpacing: 0.7,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppColors.primarySoft,
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: Text(
                          'Verified',
                          style: AppText.badge.copyWith(
                            color: AppColors.primary,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 27,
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
                              res?.fullName ?? user?.name ?? 'Verified Resident',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppText.pageTitle.copyWith(color: AppColors.onDark),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              '${res?.residentCode ?? 'RES-VERIFIED'} · ${(res?.isVoter ?? false) ? 'Registered Voter' : 'Resident'}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppText.caption.copyWith(color: AppColors.onDarkSubtle),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              res?.address ?? 'Barangay Kay-Anlog, Calamba City',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppText.caption.copyWith(color: AppColors.onDarkMuted),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      Material(
                        color: AppColors.primary,
                        borderRadius: BorderRadius.circular(13),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(13),
                          onTap: () => _showDigitalIdQr(context),
                          child: const SizedBox(
                            width: 48,
                            height: 48,
                            child: Icon(
                              Icons.qr_code_2_rounded,
                              color: AppColors.onDark,
                              size: 24,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Household Record Card (60% neutral surface + calm primarySoft icon)
                  FigmaCard(
                    padding: const EdgeInsets.all(15),
                    child: Row(
                      children: [
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: AppColors.primarySoft,
                            borderRadius: BorderRadius.circular(11),
                          ),
                          child: const Icon(Icons.home_work_outlined, color: AppColors.primary, size: 21),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                hh != null ? 'Household ${hh.householdNumber}' : 'Household Record',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppText.cardTitle.copyWith(fontWeight: FontWeight.w800),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                hh != null
                                    ? '${hh.membersCount ?? 1} family members · Head: ${hh.householdHead}'
                                    : 'Linked to Barangay Kay-Anlog census',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: AppText.caption,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        const StatusBadge(label: 'Active', tone: StatusTone.success),
                      ],
                    ),
                  ),

                  const SizedBox(height: 20),
                  const Text('Account & Preferences', style: AppText.section),
                  const SizedBox(height: 10),

                  // Unified 60-30-10 Preferences Card (calm primarySoft icons, zero rainbow)
                  FigmaCard(
                    child: Column(
                      children: [
                        _cleanMenuRow(
                          icon: Icons.person_outline_rounded,
                          title: 'Personal Details & Contact',
                          subtitle: res?.contactNumber ?? user?.email ?? '',
                          onTap: () => _showPersonalDetails(context),
                        ),
                        const Divider(height: 1, color: AppColors.border),
                        InkWell(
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
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(minHeight: 60),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                              child: Row(
                                children: [
                                  Container(
                                    width: 38,
                                    height: 38,
                                    decoration: BoxDecoration(
                                      color: AppColors.primarySoft,
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: const Icon(
                                      Icons.notifications_none_rounded,
                                      color: AppColors.primary,
                                      size: 20,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        const Text('SMS & Push Request Alerts', style: AppText.cardTitle),
                                        const SizedBox(height: 2),
                                        Text(
                                          _alertsEnabled ? 'Enabled for status & pickup updates' : 'Paused',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: AppText.caption,
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Switch.adaptive(
                                    value: _alertsEnabled,
                                    activeTrackColor: AppColors.primary,
                                    onChanged: (val) {
                                      setState(() => _alertsEnabled = val);
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            _alertsEnabled ? 'Request alerts enabled.' : 'Request alerts paused.',
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const Divider(height: 1, color: AppColors.border),
                        _cleanMenuRow(
                          icon: Icons.lock_outline_rounded,
                          title: 'Change Account Password',
                          subtitle: 'Update your account password',
                          onTap: () => _showChangePasswordDialog(context),
                        ),
                        const Divider(height: 1, color: AppColors.border),
                        _cleanMenuRow(
                          icon: Icons.verified_user_outlined,
                          title: 'Data Privacy (RA 10173)',
                          subtitle: 'View Policy',
                          onTap: () => _showPrivacyModal(context),
                        ),
                        const Divider(height: 1, color: AppColors.border),
                        _cleanMenuRow(
                          icon: Icons.system_update_outlined,
                          title: 'App Updates',
                          subtitle: _checkingUpdate
                              ? 'Checking for updates...'
                              : (latestVersion?.hasUpdate == true
                                  ? 'Update available (v${latestVersion!.latestVersion})'
                                  : (_patchNumber != null
                                      ? 'Version ${AppVersionConfig.currentVersion} (Patch #$_patchNumber) · Auto-updates on'
                                      : 'Version ${AppVersionConfig.currentVersion} · Instant auto-updates on')),
                          onTap: () => _checkForUpdates(context),
                          trailing: _checkingUpdate
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: AppColors.primary,
                                  ),
                                )
                              : (latestVersion?.hasUpdate == true
                                  ? const Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        StatusBadge(label: 'New', tone: StatusTone.info),
                                        SizedBox(width: 4),
                                        Icon(Icons.chevron_right_rounded, color: AppColors.muted, size: 22),
                                      ],
                                    )
                                  : null),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 20),

                  // Semantic destructive Sign Out button with confirmation dialog
                  SizedBox(
                    height: 52,
                    child: OutlinedButton(
                      onPressed: () => _confirmSignOut(context),
                      style: OutlinedButton.styleFrom(
                        backgroundColor: AppColors.dangerSoft,
                        foregroundColor: AppColors.danger,
                        side: const BorderSide(color: AppColors.dangerBorder),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
                      ),
                      child: const Text('Sign Out of Account'),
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

Widget _cleanMenuRow({
  required IconData icon,
  required String title,
  required String subtitle,
  required VoidCallback onTap,
  Widget? trailing,
}) {
  return InkWell(
    onTap: onTap,
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 60),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: AppColors.primarySoft,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: AppColors.primary, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: AppText.cardTitle),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.caption,
                  ),
                ],
              ),
            ),
            trailing ?? const Icon(Icons.chevron_right_rounded, color: AppColors.muted, size: 22),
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
        Text(label, style: AppText.caption),
        const SizedBox(width: 14),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: AppText.fieldLabel,
          ),
        ),
      ],
    ),
  );
}
