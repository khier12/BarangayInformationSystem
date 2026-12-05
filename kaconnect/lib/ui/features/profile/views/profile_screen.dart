import 'package:flutter/services.dart';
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
    final user = widget.controller.user;
    final res = user?.resident;
    final hh = res?.household;
    final mobileNumber = (res?.contactNumber ?? '').trim().isNotEmpty ? res!.contactNumber! : 'Not set';
    final emailAddress = (user?.email ?? '').trim().isNotEmpty ? user!.email : 'Not set';
    final address = (res?.address ?? '').trim().isNotEmpty ? res!.address : 'Not set';
    final gender = (res?.gender ?? '').trim();
    final civilStatus = (res?.civilStatus ?? '').trim();
    final demographic = [
      if (gender.isNotEmpty) gender,
      if (civilStatus.isNotEmpty) civilStatus,
    ].join(' · ');

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (ctx) => SafeArea(
        top: false,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * 0.86),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 12, 12),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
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
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        CircleAvatar(
                          radius: 22,
                          backgroundColor: AppColors.primarySoft,
                          child: Text(
                            res?.initials ?? 'KA',
                            style: AppText.cardTitle.copyWith(
                              color: AppColors.primary,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                res?.fullName ?? user?.name ?? 'Verified Resident',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppText.section,
                              ),
                              const SizedBox(height: 3),
                              Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      res?.residentCode ?? 'Verified Record',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppText.captionBold.copyWith(color: AppColors.primary),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  const StatusBadge(label: 'Verified', tone: StatusTone.success),
                                ],
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Close',
                          onPressed: () => Navigator.of(ctx).pop(),
                          icon: const Icon(Icons.close_rounded, color: AppColors.muted, size: 22),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const Divider(height: 1, color: AppColors.border),
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'CONTACT INFORMATION',
                        style: AppText.overline.copyWith(color: AppColors.muted, letterSpacing: 0.7),
                      ),
                      const SizedBox(height: 8),
                      FigmaCard(
                        child: Column(
                          children: [
                            _contactDetailRow(
                              icon: Icons.mail_outline_rounded,
                              label: 'Email Address',
                              value: emailAddress,
                            ),
                            const Divider(height: 1, color: AppColors.border),
                            _contactDetailRow(
                              icon: Icons.phone_in_talk_rounded,
                              label: 'Mobile Number',
                              value: mobileNumber,
                            ),
                            const Divider(height: 1, color: AppColors.border),
                            _contactDetailRow(
                              icon: Icons.location_on_outlined,
                              label: 'Home Address',
                              value: address,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      Text(
                        'RESIDENT RECORD',
                        style: AppText.overline.copyWith(color: AppColors.muted, letterSpacing: 0.7),
                      ),
                      const SizedBox(height: 8),
                      FigmaCard(
                        child: Column(
                          children: [
                            InkWell(
                              onTap: (res?.residentCode ?? '').isEmpty
                                  ? null
                                  : () {
                                      HapticFeedback.lightImpact();
                                      Clipboard.setData(ClipboardData(text: res!.residentCode));
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(
                                          content: Text('Resident code ${res.residentCode} copied.'),
                                        ),
                                      );
                                    },
                              child: _recordInfoRow(
                                'Resident Code',
                                res?.residentCode ?? '-',
                                trailingHint: (res?.residentCode ?? '').isNotEmpty ? 'Tap to copy' : null,
                              ),
                            ),
                            const Divider(height: 1, color: AppColors.border),
                            _recordInfoRow(
                              'Household No.',
                              hh != null ? hh.householdNumber : 'Not linked',
                            ),
                            const Divider(height: 1, color: AppColors.border),
                            _recordInfoRow(
                              'Gender & Civil Status',
                              demographic.isNotEmpty ? demographic : '-',
                            ),
                            const Divider(height: 1, color: AppColors.border),
                            _recordInfoRow(
                              'Birthdate',
                              _formatBirthdate(res?.birthdate),
                            ),
                            const Divider(height: 1, color: AppColors.border),
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                              child: Row(
                                children: [
                                  const Expanded(
                                    child: Text('Voter Status', style: AppText.caption),
                                  ),
                                  const SizedBox(width: 10),
                                  Flexible(
                                    child: StatusBadge(
                                      label: (res?.isVoter ?? false) ? 'Registered Voter' : 'Non-Voter',
                                      tone: (res?.isVoter ?? false) ? StatusTone.success : StatusTone.neutral,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),

                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceMuted,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: const Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: EdgeInsets.only(top: 1),
                              child: Icon(Icons.info_outline_rounded, color: AppColors.muted, size: 17),
                            ),
                            SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'Official census records are maintained by Barangay Kay-Anlog staff. Visit the Barangay Hall to request corrections.',
                                style: AppText.caption,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const Divider(height: 1, color: AppColors.border),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 18),
                child: FilledButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text('Done'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showChangePasswordDialog(BuildContext context) async {
    final result = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (ctx) => _ChangePasswordSheet(controller: widget.controller),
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

class _ChangePasswordSheet extends StatefulWidget {
  const _ChangePasswordSheet({required this.controller});

  final AppController controller;

  @override
  State<_ChangePasswordSheet> createState() => _ChangePasswordSheetState();
}

class _ChangePasswordSheetState extends State<_ChangePasswordSheet> {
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

  bool get _differentFromCurrent =>
      _newCtrl.text.isNotEmpty && _currentCtrl.text.isNotEmpty && _newCtrl.text != _currentCtrl.text;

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
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return PopScope(
      canPop: !_saving,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.only(bottom: bottomInset),
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.88),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 12, 12),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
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
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: AppColors.primarySoft,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Icon(
                              Icons.lock_reset_rounded,
                              color: AppColors.primary,
                              size: 21,
                            ),
                          ),
                          const SizedBox(width: 12),
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Change Account Password', style: AppText.section),
                                SizedBox(height: 2),
                                Text('Keep your resident account secure', style: AppText.caption),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: 'Close',
                            onPressed: _saving ? null : () => Navigator.of(context).pop(),
                            icon: const Icon(Icons.close_rounded, color: AppColors.muted, size: 22),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1, color: AppColors.border),
                Flexible(
                  child: SingleChildScrollView(
                    keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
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
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Padding(
                                  padding: EdgeInsets.only(top: 1),
                                  child: Icon(Icons.error_outline_rounded, color: AppColors.danger, size: 17),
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
                          const SizedBox(height: 14),
                        ],

                        const Text('Current Password', style: AppText.fieldLabel),
                        const SizedBox(height: 6),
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
                        const SizedBox(height: 14),

                        const Text('New Password', style: AppText.fieldLabel),
                        const SizedBox(height: 6),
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
                        const SizedBox(height: 6),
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

                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceMuted,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _passwordRuleRow(label: 'At least 8 characters', satisfied: _hasMinLength),
                              const SizedBox(height: 6),
                              _passwordRuleRow(label: 'Matches confirmation password', satisfied: _matchesConfirm),
                              const SizedBox(height: 6),
                              _passwordRuleRow(
                                label: 'Different from current password',
                                satisfied: _differentFromCurrent,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const Divider(height: 1, color: AppColors.border),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 18),
                  child: Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: _saving ? null : () => Navigator.of(context).pop(),
                          child: const Text('Cancel'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 2,
                        child: FilledButton(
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
                              : const Text('Update Password'),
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
}

Widget _passwordRuleRow({required String label, required bool satisfied}) {
  return Row(
    children: [
      Icon(
        satisfied ? Icons.check_circle_rounded : Icons.check_circle_outline_rounded,
        size: 16,
        color: satisfied ? AppColors.primary : AppColors.hint,
      ),
      const SizedBox(width: 8),
      Expanded(
        child: Text(
          label,
          style: AppText.caption.copyWith(
            color: satisfied ? AppColors.primary : AppColors.muted,
            fontWeight: satisfied ? FontWeight.w700 : FontWeight.w400,
          ),
        ),
      ),
    ],
  );
}

Widget _contactDetailRow({
  required IconData icon,
  required String label,
  required String value,
}) {
  return Padding(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 34,
          height: 34,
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
  );
}

Widget _recordInfoRow(String label, String value, {String? trailingHint}) {
  return Padding(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Text(label, style: AppText.caption),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                value,
                textAlign: TextAlign.right,
                style: AppText.fieldLabel,
              ),
              if (trailingHint != null) ...[
                const SizedBox(height: 1),
                Text(
                  trailingHint,
                  style: AppText.badge.copyWith(
                    color: AppColors.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    ),
  );
}

String _formatBirthdate(String? raw) {
  if (raw == null || raw.trim().isEmpty) return '-';
  final parsed = DateTime.tryParse(raw.trim());
  if (parsed == null) return raw.trim();
  const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  return '${months[parsed.month - 1]} ${parsed.day}, ${parsed.year}';
}
