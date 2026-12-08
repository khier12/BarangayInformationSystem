import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../data/models/models.dart';
import '../../../data/repositories/app_controller.dart';
import '../../../data/services/app_version.dart';
import '../../../data/services/in_app_updater.dart';
import '../../../data/services/ota_patch_service.dart';
import '../theme/app_theme.dart';

/// Custom AppBar matching the exact Kay-Anlog Connect Figma AppBar component
/// (soft sage rounded square `<` button + crisp 1px bottom border).
class KayAnlogAppBar extends StatelessWidget implements PreferredSizeWidget {
  const KayAnlogAppBar({
    super.key,
    required this.title,
    this.showBackButton = true,
    this.onBack,
    this.actions,
  });

  final String title;
  final bool showBackButton;
  final VoidCallback? onBack;
  final List<Widget>? actions;

  @override
  Size get preferredSize => const Size.fromHeight(64);

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(bottom: BorderSide(color: AppColors.border, width: 1)),
      ),
      child: SafeArea(
        bottom: false,
        child: SizedBox(
          height: 63,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Row(
              children: [
                if (showBackButton) ...[
                  Semantics(
                    button: true,
                    label: 'Go back',
                    child: Material(
                      color: AppColors.surfaceMuted,
                      borderRadius: BorderRadius.circular(12),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () {
                          HapticFeedback.selectionClick();
                          (onBack ?? () => Navigator.of(context).maybePop())();
                        },
                        child: const SizedBox(
                          width: 48,
                          height: 48,
                          child: Icon(
                            Icons.chevron_left_rounded,
                            color: AppColors.ink,
                            size: 26,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.appBar,
                  ),
                ),
                ...?actions,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Elevated white card with refined two-layer Deep Forest shadow and
/// subtle 90ms tactile press scale when interactive (static cards stay still).
class FigmaCard extends StatefulWidget {
  const FigmaCard({
    super.key,
    required this.child,
    this.borderColor = AppColors.border,
    this.borderWidth = 1.0,
    this.color = AppColors.surface,
    this.radius = 18,
    this.padding,
    this.onTap,
  });

  final Widget child;
  final Color borderColor;
  final double borderWidth;
  final Color color;
  final double radius;
  final EdgeInsetsGeometry? padding;
  final VoidCallback? onTap;

  @override
  State<FigmaCard> createState() => _FigmaCardState();
}

class _FigmaCardState extends State<FigmaCard> {
  bool _pressed = false;

  void _setPressed(bool next) {
    if (_pressed == next) return;
    setState(() => _pressed = next);
  }

  @override
  Widget build(BuildContext context) {
    final content = widget.padding != null
        ? Padding(padding: widget.padding!, child: widget.child)
        : widget.child;

    final card = Container(
      decoration: BoxDecoration(
        color: widget.color,
        borderRadius: BorderRadius.circular(widget.radius),
        border: Border.all(
          color: widget.borderColor.withValues(alpha: 0.92),
          width: widget.borderWidth,
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.deepForest.withValues(alpha: 0.035),
            blurRadius: 4,
            offset: const Offset(0, 1),
          ),
          BoxShadow(
            color: AppColors.deepForest.withValues(alpha: 0.06),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(widget.radius),
        clipBehavior: Clip.antiAlias,
        child: widget.onTap != null
            ? InkWell(
                onTap: widget.onTap,
                onHighlightChanged: _setPressed,
                splashColor: AppColors.primary.withValues(alpha: 0.08),
                highlightColor: AppColors.primary.withValues(alpha: 0.04),
                child: content,
              )
            : content,
      ),
    );

    if (widget.onTap == null || MediaQuery.disableAnimationsOf(context)) {
      return card;
    }

    return AnimatedScale(
      scale: _pressed ? 0.985 : 1.0,
      duration: _pressed ? AppMotion.press : AppMotion.exit,
      curve: AppMotion.curve,
      child: card,
    );
  }
}

/// Shared Deep Forest rounded-bottom header (30% secondary brand surface)
/// with automatic light status-bar icons and forest-to-emerald depth gradient.
class BrandHeroHeader extends StatelessWidget {
  const BrandHeroHeader({
    super.key,
    required this.child,
    this.horizontalPadding = 20,
    this.bottomPadding = 20,
    this.onTap,
  });

  final Widget child;
  final double horizontalPadding;
  final double bottomPadding;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final content = Padding(
      padding: EdgeInsets.fromLTRB(
        horizontalPadding,
        MediaQuery.of(context).padding.top + 18,
        horizontalPadding,
        bottomPadding,
      ),
      child: child,
    );

    const radius = BorderRadius.only(
      bottomLeft: Radius.circular(26),
      bottomRight: Radius.circular(26),
    );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: radius,
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [AppColors.deepForest, AppColors.forest],
          ),
          boxShadow: [
            BoxShadow(
              color: AppColors.deepForest.withValues(alpha: 0.16),
              blurRadius: 18,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: radius,
          clipBehavior: Clip.antiAlias,
          child: onTap != null ? InkWell(onTap: onTap, child: content) : content,
        ),
      ),
    );
  }
}

/// Official circular Barangay Kay-Anlog seal shared with the web portal.
class BrandSeal extends StatelessWidget {
  const BrandSeal({super.key, this.size = 50});

  final double size;

  static const assetPath = 'assets/images/logo_kay_anlog.jpg';

  @override
  Widget build(BuildContext context) {
    final borderWidth = (size * 0.045).clamp(1.2, 2.5);
    final cachePx = (size * MediaQuery.devicePixelRatioOf(context)).round().clamp(48, 384);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: AppColors.surface,
        border: Border.all(
          color: AppColors.surface.withValues(alpha: 0.92),
          width: borderWidth,
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.deepForest.withValues(alpha: 0.18),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: ClipOval(
        child: Image.asset(
          assetPath,
          width: size,
          height: size,
          cacheWidth: cachePx,
          cacheHeight: cachePx,
          fit: BoxFit.cover,
          filterQuality: FilterQuality.medium,
          errorBuilder: (_, _, _) => Container(
            color: AppColors.primary,
            alignment: Alignment.center,
            child: Icon(
              Icons.verified_user_rounded,
              color: AppColors.onDark,
              size: size * 0.52,
            ),
          ),
        ),
      ),
    );
  }
}

class StatusBadge extends StatelessWidget {
  const StatusBadge({super.key, required this.label, this.tone});

  final String label;
  final StatusTone? tone;

  static StatusTone toneForStatus(String status) {
    return switch (status.toLowerCase()) {
      'completed' || 'resolved' || 'closed' || 'issued' || 'recorded' || 'paid' || 'verified' || 'released' || 'settled' || 'queued' =>
        StatusTone.success,
      'awaiting payment' || 'pending' || 'submitted' || 'in progress' || 'assigned' || 'staff review' || 'under mediation' || 'mediation' =>
        StatusTone.warning,
      'for pickup' || 'accepted' || 'scheduled' || 'responding' || 'standard' || 'active' || 'ready to claim' =>
        StatusTone.info,
      'declined' || 'dismissed' || 'cancelled' || 'expired' => StatusTone.danger,
      _ => StatusTone.neutral,
    };
  }

  @override
  Widget build(BuildContext context) {
    final resolved = tone ?? toneForStatus(label);
    final (bg, fg) = switch (resolved) {
      StatusTone.success => (AppColors.primarySoft, AppColors.primary),
      StatusTone.warning => (AppColors.amberSoft, AppColors.amberDark),
      StatusTone.info => (AppColors.infoSoft, AppColors.info),
      StatusTone.danger => (AppColors.dangerSoft, AppColors.danger),
      StatusTone.neutral => (AppColors.surfaceMuted, AppColors.muted),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: fg.withValues(alpha: 0.18)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 5.5,
            height: 5.5,
            decoration: BoxDecoration(color: fg, shape: BoxShape.circle),
          ),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppText.badge.copyWith(color: fg),
            ),
          ),
        ],
      ),
    );
  }
}

enum StatusTone { success, warning, info, danger, neutral }

String formatShortDate(DateTime? dt) {
  if (dt == null) return 'Just now';
  final local = dt.toLocal();
  const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  final hour = local.hour % 12 == 0 ? 12 : local.hour % 12;
  final min = local.minute.toString().padLeft(2, '0');
  final ampm = local.hour >= 12 ? 'PM' : 'AM';
  return '${months[local.month - 1]} ${local.day}, ${local.year} · $hour:$min $ampm';
}

String formatCompactDate(DateTime? dt) {
  if (dt == null) return 'Just now';
  final local = dt.toLocal();
  const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  final hour = local.hour % 12 == 0 ? 12 : local.hour % 12;
  final min = local.minute.toString().padLeft(2, '0');
  final ampm = local.hour >= 12 ? 'PM' : 'AM';
  return '${months[local.month - 1]} ${local.day}, $hour:$min $ampm';
}

/// Official Digital Resident ID QR popup shared by Home and Profile headers.
void showDigitalResidentIdDialog(BuildContext context, UserModel? user) {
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
              Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [AppColors.deepForest, AppColors.forest],
                  ),
                ),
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

bool _updateCheckInFlight = false;

/// Silently checks for post-update "What's New" notes, `/api/v1/app-version`
/// (major APK releases), and Shorebird OTA patches (works before AND after login).
///
/// Pass [forcePrompt] = true on explicit user pull-to-refresh so dismissing a
/// previous prompt with "Later" still lets the resident re-trigger the update dialog.
Future<void> checkAndPromptAppUpdate(
  BuildContext context,
  AppController controller, {
  bool forcePrompt = false,
}) async {
  if (!context.mounted || _updateCheckInFlight) return;
  _updateCheckInFlight = true;

  try {
    try {
      final activePatch = await OtaPatchService.readCurrentPatchNumber();
      if (activePatch != null &&
          activePatch > 0 &&
          AppVersionConfig.whatsNewHighlights.isNotEmpty) {
        final shouldShow = await controller.claimWhatsNewForPatch(activePatch);
        if (shouldShow && context.mounted) {
          await showWhatsNewDialog(context, patchNumber: activePatch);
        }
      }
    } catch (_) {
      // Ignore What's New check failures.
    }

    if (!context.mounted || (!forcePrompt && controller.hasPromptedUpdate)) return;
    try {
      final info = await controller.checkAppUpdate();
      if (!context.mounted || (!forcePrompt && controller.hasPromptedUpdate)) return;
      if (info.hasUpdate) {
        controller.markUpdatePrompted();
        await showAppUpdateDialog(context, info);
        return;
      }
    } catch (_) {
      // Silent background check — never disrupt offline launches.
    }

    try {
      final otaStatus = await OtaPatchService.checkAndDownloadPatch();
      if (!context.mounted || (!forcePrompt && controller.hasPromptedUpdate)) return;
      if (otaStatus == OtaCheckResult.restartRequired) {
        controller.markUpdatePrompted();
        await showOtaRestartDialog(context);
      }
    } catch (_) {
      // Ignore OTA check errors in offline or non-Shorebird builds.
    }
  } finally {
    _updateCheckInFlight = false;
  }
}

/// Refreshes resident data for pull-to-refresh and triggers a background
/// app/OTA update check without holding the pull-to-refresh spinner open.
Future<void> refreshDataAndCheckUpdates(
  BuildContext context,
  AppController controller,
) async {
  await controller.refreshAll();
  if (!context.mounted) return;
  unawaited(checkAndPromptAppUpdate(context, controller, forcePrompt: true));
}

/// Shows the "What's New" changelog modal automatically once right after the
/// app restarts into a newly applied Shorebird OTA patch.
Future<void> showWhatsNewDialog(BuildContext context, {int? patchNumber}) {
  final versionBadge = patchNumber != null
      ? '${AppVersionConfig.displayLabel} · Patch #$patchNumber'
      : AppVersionConfig.displayLabel;

  return showDialog<void>(
    context: context,
    builder: (ctx) => Dialog(
      backgroundColor: AppColors.surface,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 360,
          maxHeight: MediaQuery.sizeOf(ctx).height * 0.84,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [AppColors.deepForest, AppColors.forest],
                ),
              ),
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
                      Icons.system_update_rounded,
                      color: AppColors.onDark,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          "WHAT'S NEW",
                          style: AppText.overline.copyWith(
                            color: AppColors.onDarkMuted,
                            letterSpacing: 0.8,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Kay-Anlog Connect Updated',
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
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppColors.primarySoft,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(color: AppColors.primaryBorder),
                        ),
                        child: Text(
                          versionBadge,
                          style: AppText.badge.copyWith(color: AppColors.primary),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceMuted,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (var i = 0; i < AppVersionConfig.whatsNewHighlights.length; i++) ...[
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
                                  child: Text(
                                    AppVersionConfig.whatsNewHighlights[i],
                                    style: AppText.body,
                                  ),
                                ),
                              ],
                            ),
                            if (i < AppVersionConfig.whatsNewHighlights.length - 1)
                              const SizedBox(height: 10),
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
                child: const Text('Got It'),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Shows a mandatory (no-Later) Update Ready dialog after a Shorebird OTA patch
/// finishes downloading silently in the background. Tapping Restart Now cleanly
/// restarts the Android app so the new update applies immediately.
Future<void> showOtaRestartDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => const _OtaRestartDialog(),
  );
}

class _OtaRestartDialog extends StatefulWidget {
  const _OtaRestartDialog();

  @override
  State<_OtaRestartDialog> createState() => _OtaRestartDialogState();
}

class _OtaRestartDialogState extends State<_OtaRestartDialog> {
  bool _restarting = false;

  Future<void> _restart() async {
    if (_restarting) return;
    setState(() => _restarting = true);
    final restarted = await InAppUpdater.restartApp();
    if (!restarted && mounted) {
      setState(() => _restarting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please close and reopen Kay-Anlog Connect to apply the update.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: Dialog(
        backgroundColor: AppColors.surface,
        insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        clipBehavior: Clip.antiAlias,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: SingleChildScrollView(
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
                          Icons.system_update_rounded,
                          color: AppColors.onDark,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'NEW UPDATE READY',
                              style: AppText.overline.copyWith(
                                color: AppColors.onDarkMuted,
                                letterSpacing: 0.8,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Update Ready to Apply',
                              style: AppText.cardTitle.copyWith(color: AppColors.onDark),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.primarySoft,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppColors.primaryBorder),
                        ),
                        child: const Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              Icons.check_circle_outline_rounded,
                              color: AppColors.primary,
                              size: 18,
                            ),
                            SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'A new Kay-Anlog Connect update has been downloaded automatically. Restart the app now to apply the latest changes.',
                                style: AppText.body,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),
                      FilledButton.icon(
                        onPressed: _restarting ? null : _restart,
                        icon: _restarting
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: AppColors.onDark,
                                ),
                              )
                            : const Icon(Icons.restart_alt_rounded, size: 20),
                        label: Text(_restarting ? 'Restarting...' : 'Restart Now'),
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

/// Shows the Kay-Anlog Connect in-app update dialog. On Android, streams the
/// APK directly inside the app with a live progress bar and launches Android's
/// native package installer (no browser redirect).
Future<void> showAppUpdateDialog(BuildContext context, AppVersionInfo info) {
  return showDialog<void>(
    context: context,
    barrierDismissible: !info.isRequired,
    builder: (ctx) => _AppUpdateDialog(info: info),
  );
}

enum _UpdatePhase { idle, downloading, permissionRequired, readyToInstall, error }

class _AppUpdateDialog extends StatefulWidget {
  const _AppUpdateDialog({required this.info});

  final AppVersionInfo info;

  @override
  State<_AppUpdateDialog> createState() => _AppUpdateDialogState();
}

class _AppUpdateDialogState extends State<_AppUpdateDialog> with WidgetsBindingObserver {
  _UpdatePhase _phase = _UpdatePhase.idle;
  double? _progress;
  int _receivedBytes = 0;
  int _totalBytes = 0;
  String? _downloadedPath;
  String? _errorMessage;
  bool _cancelled = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    _cancelled = true;
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // When returning from Android's "Install unknown apps" settings screen,
    // automatically launch the installer if permission was granted.
    if (state == AppLifecycleState.resumed &&
        _phase == _UpdatePhase.permissionRequired &&
        _downloadedPath != null) {
      _resumeInstallAfterPermission();
    }
  }

  Future<void> _resumeInstallAfterPermission() async {
    final allowed = await InAppUpdater.canInstallPackages();
    if (!mounted || !allowed || _downloadedPath == null) return;
    await _launchInstaller(_downloadedPath!);
  }

  Future<void> _startUpdate() async {
    if (!widget.info.hasDownloadUrl) return;

    if (!InAppUpdater.isSupported) {
      await _openInBrowser();
      return;
    }

    setState(() {
      _phase = _UpdatePhase.downloading;
      _progress = null;
      _receivedBytes = 0;
      _totalBytes = 0;
      _errorMessage = null;
      _cancelled = false;
    });

    try {
      final path = await InAppUpdater.downloadApk(
        url: widget.info.downloadUrl,
        isCancelled: () => _cancelled || !mounted,
        onProgress: (progress, received, total) {
          if (!mounted) return;
          setState(() {
            _progress = progress;
            _receivedBytes = received;
            _totalBytes = total;
          });
        },
      );
      if (!mounted) return;
      _downloadedPath = path;
      await _launchInstaller(path);
    } on UpdateCancelledException {
      if (!mounted) return;
      setState(() => _phase = _UpdatePhase.idle);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _phase = _UpdatePhase.error;
        _errorMessage = e.toString();
      });
    }
  }

  Future<void> _launchInstaller(String path) async {
    try {
      final status = await InAppUpdater.installApk(path);
      if (!mounted) return;
      setState(() {
        _phase = status == InAppInstallStatus.permissionRequired
            ? _UpdatePhase.permissionRequired
            : _UpdatePhase.readyToInstall;
        _errorMessage = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _phase = _UpdatePhase.error;
        _errorMessage = e.toString();
      });
    }
  }

  Future<void> _openInBrowser() async {
    final uri = Uri.tryParse(widget.info.downloadUrl);
    final launched = uri != null && await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!launched) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Unable to open the update download link right now.')),
        );
      }
      return;
    }
    if (!widget.info.isRequired && mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final info = widget.info;
    final isDownloading = _phase == _UpdatePhase.downloading;
    final canDismiss = !info.isRequired && !isDownloading;

    final percentLabel = _progress != null ? '${(_progress! * 100).round()}%' : null;
    final sizeLabel = _totalBytes > 0
        ? '${InAppUpdater.formatMegabytes(_receivedBytes)} / ${InAppUpdater.formatMegabytes(_totalBytes)}'
        : (_receivedBytes > 0 ? InAppUpdater.formatMegabytes(_receivedBytes) : 'Connecting...');

    return PopScope(
      canPop: canDismiss,
      child: Dialog(
        backgroundColor: AppColors.surface,
        insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        clipBehavior: Clip.antiAlias,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: SingleChildScrollView(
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
                          Icons.system_update_rounded,
                          color: AppColors.onDark,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              info.isRequired ? 'REQUIRED UPDATE' : 'APP UPDATE',
                              style: AppText.overline.copyWith(
                                color: AppColors.onDarkMuted,
                                letterSpacing: 0.8,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              info.isRequired ? 'Update Required' : 'New Version Available',
                              style: AppText.cardTitle.copyWith(color: AppColors.onDark),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                        decoration: BoxDecoration(
                          color: info.isRequired ? AppColors.amberSoft : AppColors.primarySoft,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: info.isRequired ? AppColors.border : AppColors.primaryBorder,
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              AppVersionConfig.displayLabel,
                              style: AppText.captionBold.copyWith(color: AppColors.muted),
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 8),
                              child: Icon(
                                Icons.arrow_forward_rounded,
                                size: 16,
                                color: info.isRequired ? AppColors.amberDark : AppColors.primary,
                              ),
                            ),
                            Text(
                              'v${info.latestVersion}',
                              style: AppText.captionBold.copyWith(
                                color: info.isRequired ? AppColors.amberDark : AppColors.primary,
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
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text("What's new", style: AppText.captionBold),
                            const SizedBox(height: 4),
                            Text(info.releaseNotes, style: AppText.bodyMuted),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      if (isDownloading) ...[
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.primarySoft,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: AppColors.primaryBorder),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  const Text('Downloading update...', style: AppText.captionBold),
                                  Text(
                                    percentLabel ?? '...',
                                    style: AppText.captionBold.copyWith(color: AppColors.primary),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(999),
                                child: LinearProgressIndicator(
                                  value: _progress,
                                  minHeight: 7,
                                  backgroundColor: AppColors.surface,
                                  color: AppColors.primary,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(sizeLabel, style: AppText.caption),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        if (!info.isRequired)
                          TextButton(
                            onPressed: () {
                              _cancelled = true;
                              Navigator.of(context).pop();
                            },
                            child: const Text('Cancel Download'),
                          ),
                      ] else if (_phase == _UpdatePhase.permissionRequired) ...[
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.amberSoft,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: const Text(
                            'Allow "Install unknown apps" for Kay-Anlog Connect in Android Settings (one-time only), then tap Install Update below.',
                            style: AppText.caption,
                          ),
                        ),
                        const SizedBox(height: 14),
                        FilledButton.icon(
                          onPressed: _downloadedPath == null
                              ? _startUpdate
                              : () => _launchInstaller(_downloadedPath!),
                          icon: const Icon(Icons.install_mobile_rounded, size: 19),
                          label: const Text('Install Update'),
                        ),
                        if (!info.isRequired) ...[
                          const SizedBox(height: 6),
                          TextButton(
                            onPressed: () => Navigator.of(context).pop(),
                            child: const Text('Later'),
                          ),
                        ],
                      ] else if (_phase == _UpdatePhase.readyToInstall) ...[
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.primarySoft,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: AppColors.primaryBorder),
                          ),
                          child: const Text(
                            'Update downloaded! Tap Update on the Android prompt to apply it right away.',
                            style: AppText.caption,
                          ),
                        ),
                        const SizedBox(height: 14),
                        FilledButton.icon(
                          onPressed: _downloadedPath == null
                              ? _startUpdate
                              : () => _launchInstaller(_downloadedPath!),
                          icon: const Icon(Icons.install_mobile_rounded, size: 19),
                          label: const Text('Install Update'),
                        ),
                        if (!info.isRequired) ...[
                          const SizedBox(height: 6),
                          TextButton(
                            onPressed: () => Navigator.of(context).pop(),
                            child: const Text('Close'),
                          ),
                        ],
                      ] else ...[
                        if (_phase == _UpdatePhase.error && _errorMessage != null) ...[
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
                                const Icon(
                                  Icons.error_outline_rounded,
                                  color: AppColors.danger,
                                  size: 16,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    _errorMessage!,
                                    style: AppText.caption.copyWith(color: AppColors.danger),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 14),
                        ] else ...[
                          const Text(
                            'Tap Update Now to download and install this update directly inside Kay-Anlog Connect.',
                            style: AppText.caption,
                          ),
                          const SizedBox(height: 16),
                        ],
                        FilledButton.icon(
                          onPressed: !info.hasDownloadUrl ? null : _startUpdate,
                          icon: const Icon(Icons.system_update_alt_rounded, size: 19),
                          label: Text(_phase == _UpdatePhase.error ? 'Retry Update' : 'Update Now'),
                        ),
                        if (_phase == _UpdatePhase.error && info.hasDownloadUrl) ...[
                          const SizedBox(height: 6),
                          TextButton(
                            onPressed: _openInBrowser,
                            child: const Text('Download in Browser Instead'),
                          ),
                        ],
                        if (!info.isRequired) ...[
                          const SizedBox(height: 4),
                          TextButton(
                            onPressed: () => Navigator.of(context).pop(),
                            child: const Text('Later'),
                          ),
                        ],
                      ],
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
