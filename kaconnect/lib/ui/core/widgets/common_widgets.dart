import 'package:material_ui/material_ui.dart';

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
