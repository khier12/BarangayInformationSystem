import 'package:material_ui/material_ui.dart';

import '../../../data/repositories/app_controller.dart';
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
                    color: const Color(0xFFECF1ED),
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
                    style: const TextStyle(
                      color: AppColors.ink,
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.3,
                    ),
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

/// Custom-painted shield emblem matching the exact Kay-Anlog Connect Figma BrandSeal.
class BrandSeal extends StatelessWidget {
  const BrandSeal({super.key, this.size = 50});

  final double size;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _BrandSealPainter(),
    );
  }
}

class _BrandSealPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 56.0;
    final outerRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(0, 0, 56 * s, 56 * s),
      Radius.circular(16 * s),
    );
    canvas.drawRRect(outerRect, Paint()..color = AppColors.primary);

    final ringRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(2.5 * s, 2.5 * s, 51 * s, 51 * s),
      Radius.circular(13.5 * s),
    );
    canvas.drawRRect(
      ringRect,
      Paint()
        ..color = AppColors.amber
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2 * s,
    );

    final shield = Path()
      ..moveTo(28 * s, 12 * s)
      ..lineTo(42 * s, 19 * s)
      ..lineTo(42 * s, 30 * s)
      ..cubicTo(42 * s, 37.8 * s, 36 * s, 43.8 * s, 28 * s, 46 * s)
      ..cubicTo(20 * s, 43.8 * s, 14 * s, 37.8 * s, 14 * s, 30 * s)
      ..lineTo(14 * s, 19 * s)
      ..close();

    canvas.drawPath(shield, Paint()..color = AppColors.deepForest);
    canvas.drawPath(
      shield,
      Paint()
        ..color = AppColors.primarySoft
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0 * s,
    );

    final check = Path()
      ..moveTo(22.5 * s, 29 * s)
      ..lineTo(26.2 * s, 32.8 * s)
      ..lineTo(34.5 * s, 24.5 * s);
    canvas.drawPath(
      check,
      Paint()
        ..color = AppColors.amber
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.2 * s
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class StatusBadge extends StatelessWidget {
  const StatusBadge({super.key, required this.label, this.tone});

  final String label;
  final StatusTone? tone;

  static StatusTone toneForStatus(String status) {
    return switch (status.toLowerCase()) {
      'completed' || 'resolved' || 'paid' || 'verified' || 'released' || 'queued' => StatusTone.success,
      'awaiting payment' || 'pending' || 'submitted' || 'in progress' || 'assigned' || 'staff review' =>
        StatusTone.warning,
      'responding' || 'standard' || 'active' || 'ready to claim' => StatusTone.info,
      'declined' || 'cancelled' || 'expired' => StatusTone.danger,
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
      StatusTone.neutral => (const Color(0xFFECF1ED), AppColors.muted),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: fg,
          fontSize: 11,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.1,
        ),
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

Future<void> showServerConfigDialog(BuildContext context, AppController controller) async {
  FocusManager.instance.primaryFocus?.unfocus();
  final textController = TextEditingController(text: controller.baseUrl);
  String? statusMsg;
  bool isOk = false;
  bool testing = false;

  await showDialog<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Row(
          children: [
            Icon(Icons.dns_rounded, color: AppColors.primary),
            SizedBox(width: 8),
            Text('Laravel Server URL', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Connect Kay-Anlog Connect to your running BarangayInformationSystem Laravel server.',
              style: TextStyle(fontSize: 12.5, color: AppColors.muted),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: textController,
              decoration: const InputDecoration(
                labelText: 'Base URL',
                hintText: 'http://127.0.0.1:8000',
              ),
              keyboardType: TextInputType.url,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                ActionChip(
                  label: const Text('Localhost', style: TextStyle(fontSize: 11)),
                  onPressed: () => textController.text = 'http://127.0.0.1:8000',
                ),
                ActionChip(
                  label: const Text('Android Emu', style: TextStyle(fontSize: 11)),
                  onPressed: () => textController.text = 'http://10.0.2.2:8000',
                ),
                ActionChip(
                  label: const Text('LAN IP', style: TextStyle(fontSize: 11)),
                  onPressed: () => textController.text = 'http://10.154.140.22:8000',
                ),
              ],
            ),
            if (statusMsg != null) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: isOk ? AppColors.primarySoft : AppColors.dangerSoft,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: [
                    Icon(
                      isOk ? Icons.check_circle_rounded : Icons.error_outline_rounded,
                      size: 16,
                      color: isOk ? AppColors.primary : AppColors.danger,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        statusMsg!,
                        style: TextStyle(
                          fontSize: 12,
                          color: isOk ? AppColors.primary : AppColors.danger,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Close'),
          ),
          FilledButton(
            onPressed: testing
                ? null
                : () async {
                    setState(() {
                      testing = true;
                      statusMsg = null;
                    });
                    try {
                      final health = await controller.testConnection(textController.text);
                      setState(() {
                        isOk = true;
                        statusMsg = 'Connected: ${health['app'] ?? 'OK'}';
                      });
                    } catch (e) {
                      setState(() {
                        isOk = false;
                        statusMsg = e.toString();
                      });
                    } finally {
                      setState(() => testing = false);
                    }
                  },
            child: testing
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                  )
                : const Text('Save & Test'),
          ),
        ],
      ),
    ),
  );
}
