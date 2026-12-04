import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../data/models/models.dart';
import '../../../data/services/app_version.dart';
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
                  Material(
                    color: AppColors.surfaceMuted,
                    borderRadius: BorderRadius.circular(12),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: onBack ?? () => Navigator.of(context).maybePop(),
                      child: const SizedBox(
                        width: 44,
                        height: 44,
                        child: Icon(
                          Icons.chevron_left_rounded,
                          color: AppColors.ink,
                          size: 26,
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

/// Elevated white card with soft emerald-tinted shadow matching the Figma cards.
class FigmaCard extends StatelessWidget {
  const FigmaCard({
    super.key,
    required this.child,
    this.borderColor = AppColors.border,
    this.borderWidth = 1.0,
    this.color = AppColors.surface,
    this.radius = 16,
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
  Widget build(BuildContext context) {
    final content = padding != null ? Padding(padding: padding!, child: child) : child;
    return Container(
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: borderColor, width: borderWidth),
        boxShadow: [
          BoxShadow(
            color: AppColors.deepForest.withValues(alpha: 0.05),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(radius),
        clipBehavior: Clip.antiAlias,
        child: onTap != null ? InkWell(onTap: onTap, child: content) : content,
      ),
    );
  }
}

/// Shared Deep Forest rounded-bottom header (30% secondary brand surface)
/// used consistently across Login, Home, Services, Requests, and Profile.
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

    return Container(
      decoration: BoxDecoration(
        borderRadius: const BorderRadius.only(
          bottomLeft: Radius.circular(24),
          bottomRight: Radius.circular(24),
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.deepForest.withValues(alpha: 0.14),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Material(
        color: AppColors.deepForest,
        borderRadius: const BorderRadius.only(
          bottomLeft: Radius.circular(24),
          bottomRight: Radius.circular(24),
        ),
        clipBehavior: Clip.antiAlias,
        child: onTap != null ? InkWell(onTap: onTap, child: content) : content,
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
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: AppText.badge.copyWith(color: fg),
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

/// Shows the Kay-Anlog Connect in-app update dialog directing Android residents
/// to download and install the latest signed APK from GitHub Releases.
Future<void> showAppUpdateDialog(BuildContext context, AppVersionInfo info) {
  return showDialog<void>(
    context: context,
    barrierDismissible: !info.isRequired,
    builder: (ctx) => PopScope(
      canPop: !info.isRequired,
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
                      const SizedBox(height: 12),
                      const Text(
                        'Tap Download Update to open the latest Kay-Anlog Connect APK and install it over your existing app.',
                        style: AppText.caption,
                      ),
                      const SizedBox(height: 18),
                      FilledButton.icon(
                        onPressed: !info.hasDownloadUrl
                            ? null
                            : () async {
                                final uri = Uri.tryParse(info.downloadUrl);
                                final launched = uri != null &&
                                    await launchUrl(uri, mode: LaunchMode.externalApplication);
                                if (!launched) {
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text('Unable to open the update download link right now.'),
                                      ),
                                    );
                                  }
                                  return;
                                }
                                if (!info.isRequired && ctx.mounted) {
                                  Navigator.of(ctx).pop();
                                }
                              },
                        icon: const Icon(Icons.download_rounded, size: 19),
                        label: const Text('Download Update'),
                      ),
                      if (!info.isRequired) ...[
                        const SizedBox(height: 6),
                        TextButton(
                          onPressed: () => Navigator.of(ctx).pop(),
                          child: const Text('Later'),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
