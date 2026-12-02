import 'package:material_ui/material_ui.dart';

import '../../../data/repositories/app_controller.dart';
import '../theme/app_theme.dart';

/// Custom shield emblem matching the Kay-Anlog Connect Figma BrandSeal component.
class BrandSeal extends StatelessWidget {
  const BrandSeal({super.key, this.size = 48});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: AppColors.primary,
        borderRadius: BorderRadius.circular(size * 0.28),
        border: Border.all(color: AppColors.amber, width: 2),
        boxShadow: [
          BoxShadow(
            color: AppColors.deepForest.withValues(alpha: 0.22),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Center(
        child: Icon(
          Icons.verified_user_rounded,
          color: const Color(0xFFE8F5ED),
          size: size * 0.56,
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
      'completed' || 'resolved' || 'paid' || 'verified' || 'released' => StatusTone.success,
      'awaiting payment' || 'pending' || 'submitted' || 'in progress' || 'assigned' => StatusTone.warning,
      'responding' || 'standard' || 'active' => StatusTone.info,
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
