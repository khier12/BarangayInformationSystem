import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../../data/models/models.dart';
import '../../../../data/repositories/app_controller.dart';
import '../../../../data/services/app_version.dart';
import '../../../../data/services/ota_patch_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common_widgets.dart';
import 'change_password_screen.dart';
import 'personal_details_screen.dart';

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
      await showOtaRestartDialog(context);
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
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => PersonalDetailsScreen(controller: widget.controller),
      ),
    );
  }

  Future<void> _showChangePasswordDialog(BuildContext context) async {
    final result = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => ChangePasswordScreen(controller: widget.controller),
      ),
    );

    if (result != null && result.isNotEmpty && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(result)));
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
    const commitments = [
      (
        'Official Civic Use Only',
        'Strictly for resident verification, certificates, blotters, and incident response.',
      ),
      (
        'Protected & Confidential',
        'Token-secured access; confidential Sumbong reports hide your identity from lists.',
      ),
      (
        'Your Privacy Rights',
        'Review your record anytime or visit Barangay Kay-Anlog Hall to request updates.',
      ),
    ];

    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: AppColors.surface,
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        clipBehavior: Clip.antiAlias,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: 360,
            maxHeight: MediaQuery.sizeOf(ctx).height * 0.82,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                color: AppColors.deepForest,
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: AppColors.primary,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.verified_user_rounded,
                        color: AppColors.onDark,
                        size: 21,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'REPUBLIC ACT NO. 10173',
                            style: AppText.overline.copyWith(
                              color: AppColors.onDarkMuted,
                              letterSpacing: 0.8,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Data Privacy Notice',
                            style: AppText.cardTitle.copyWith(color: AppColors.onDark),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 14),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'Barangay Kay-Anlog processes your resident data solely for official barangay services under the Data Privacy Act of 2012.',
                        style: AppText.bodyMuted,
                      ),
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(13),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceMuted,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            for (var i = 0; i < commitments.length; i++) ...[
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Padding(
                                    padding: EdgeInsets.only(top: 2),
                                    child: Icon(
                                      Icons.check_circle_outline_rounded,
                                      color: AppColors.primary,
                                      size: 16,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(commitments[i].$1, style: AppText.captionBold),
                                        const SizedBox(height: 2),
                                        Text(commitments[i].$2, style: AppText.caption),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              if (i < commitments.length - 1) const SizedBox(height: 10),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 18),
                child: FilledButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text('Understood'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.controller.user;
    final res = user?.resident;
    final hh = res?.household;
    final latestVersion = widget.controller.latestVersionInfo;

    final contactSummary = (res?.contactNumber ?? '').trim().isNotEmpty
        ? res!.contactNumber!
        : (user?.email ?? '');
    final personalSubtitle = [
      if (contactSummary.isNotEmpty) contactSummary,
      if (hh != null) 'Household ${hh.householdNumber}',
    ].join(' · ');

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
                        borderRadius: BorderRadius.circular(14),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: () => _showDigitalIdQr(context),
                          child: Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: AppColors.onDark.withValues(alpha: 0.18),
                              ),
                            ),
                            child: const Icon(
                              Icons.qr_code_2_rounded,
                              color: AppColors.onDark,
                              size: 24,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                    decoration: BoxDecoration(
                      color: AppColors.onDark.withValues(alpha: 0.09),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: AppColors.onDark.withValues(alpha: 0.12),
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.verified_rounded,
                          color: AppColors.onDarkSubtle,
                          size: 16,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Tap card to present your Digital Resident QR ID',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.caption.copyWith(
                              color: AppColors.onDarkSubtle,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        const Icon(
                          Icons.chevron_right_rounded,
                          color: AppColors.onDarkMuted,
                          size: 18,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            Padding(
              padding: const EdgeInsets.fromLTRB(20, 22, 20, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'ACCOUNT & SECURITY',
                    style: AppText.overline.copyWith(color: AppColors.muted, letterSpacing: 0.7),
                  ),
                  const SizedBox(height: 8),

                  FigmaCard(
                    child: Column(
                      children: [
                        _cleanMenuRow(
                          icon: Icons.person_outline_rounded,
                          title: 'Personal Details & Contact',
                          subtitle: personalSubtitle,
                          onTap: () => _showPersonalDetails(context),
                        ),
                        const Divider(height: 1, indent: 66, color: AppColors.border),
                        _cleanMenuRow(
                          icon: Icons.lock_outline_rounded,
                          title: 'Change Account Password',
                          subtitle: 'Update your account password',
                          onTap: () => _showChangePasswordDialog(context),
                        ),
                        const Divider(height: 1, indent: 66, color: AppColors.border),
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
                            constraints: const BoxConstraints(minHeight: 62),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                              child: Row(
                                children: [
                                  Container(
                                    width: 38,
                                    height: 38,
                                    decoration: BoxDecoration(
                                      color: AppColors.primarySoft,
                                      borderRadius: BorderRadius.circular(11),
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
                      ],
                    ),
                  ),

                  const SizedBox(height: 20),
                  Text(
                    'PRIVACY & APP',
                    style: AppText.overline.copyWith(color: AppColors.muted, letterSpacing: 0.7),
                  ),
                  const SizedBox(height: 8),

                  FigmaCard(
                    child: Column(
                      children: [
                        _cleanMenuRow(
                          icon: Icons.verified_user_outlined,
                          title: 'Data Privacy (RA 10173)',
                          subtitle: 'How Barangay Kay-Anlog protects your data',
                          onTap: () => _showPrivacyModal(context),
                        ),
                        const Divider(height: 1, indent: 66, color: AppColors.border),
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

                  const SizedBox(height: 22),

                  // Semantic destructive Sign Out button with confirmation dialog
                  SizedBox(
                    height: 52,
                    child: OutlinedButton(
                      onPressed: () => _confirmSignOut(context),
                      style: OutlinedButton.styleFrom(
                        backgroundColor: AppColors.dangerSoft,
                        foregroundColor: AppColors.danger,
                        side: const BorderSide(color: AppColors.dangerBorder),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      child: const Text('Sign Out of Account'),
                    ),
                  ),

                  const SizedBox(height: 16),
                  Text(
                    'Kay-Anlog Connect ${AppVersionConfig.displayLabel} · Barangay Kay-Anlog',
                    textAlign: TextAlign.center,
                    style: AppText.caption.copyWith(color: AppColors.hint),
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
      constraints: const BoxConstraints(minHeight: 62),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: AppColors.primarySoft,
                borderRadius: BorderRadius.circular(11),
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
