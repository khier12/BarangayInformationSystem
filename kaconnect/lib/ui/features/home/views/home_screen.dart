import 'package:material_ui/material_ui.dart';

import '../../../../data/models/models.dart';
import '../../../../data/repositories/app_controller.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../incidents/views/report_incident_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({
    super.key,
    required this.controller,
    required this.onNavigateTab,
    required this.onOpenRequestDetail,
  });

  final AppController controller;
  final void Function(int tabIndex) onNavigateTab;
  final void Function(ServiceRequestModel request) onOpenRequestDetail;

  @override
  Widget build(BuildContext context) {
    final dash = controller.dashboard;
    final user = controller.user;
    final resident = user?.resident;
    final activeReq = dash?.activeRequest;
    final activeCount =
        (dash?.requestCounts['pending'] ?? 0) + (dash?.requestCounts['awaiting_payment'] ?? 0);

    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: () => controller.refreshAll(),
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          // Deep Forest Hero Header with smooth rounded bottom corners
          Container(
            decoration: BoxDecoration(
              color: AppColors.deepForest,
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
            padding: EdgeInsets.fromLTRB(
              20,
              MediaQuery.of(context).padding.top + 18,
              20,
              20,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Magandang araw, ${user?.firstName ?? 'Resident'}!',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.35,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            resident?.household != null
                                ? '${resident!.address} · Verified Resident (${resident.household!.householdNumber})'
                                : (resident?.address ?? 'Verified Resident · Barangay Kay-Anlog'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Color(0xFFB5D1C5),
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                            ),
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
                        onTap: () => controller.refreshAll(),
                        child: const SizedBox(
                          width: 48,
                          height: 48,
                          child: Icon(
                            Icons.notifications_none_rounded,
                            color: Colors.white,
                            size: 24,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Material(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(12),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => onNavigateTab(1),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 48),
                      child: const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                        child: Row(
                          children: [
                            Icon(Icons.search_rounded, color: Color(0xFF7B8E83), size: 20),
                            SizedBox(width: 10),
                            Text(
                              'Search clearances, forms, or requests...',
                              style: TextStyle(color: Color(0xFF7B8E83), fontSize: 13.5),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          if (controller.error != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.dangerSoft,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  controller.error!,
                  style: const TextStyle(color: AppColors.danger, fontSize: 12),
                ),
              ),
            ),

          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Quick Barangay Services',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: AppColors.ink,
                    letterSpacing: -0.2,
                  ),
                ),
                const SizedBox(height: 12),

                // 2x2 Quick Services Grid (1:1 match to Screens/02_Home_Dashboard.png)
                GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  childAspectRatio: 1.28,
                  children: [
                    _QuickTile(
                      icon: Icons.description_outlined,
                      iconBg: AppColors.primarySoft,
                      iconColor: AppColors.primary,
                      title: 'Certificates',
                      subtitle: 'Clearance & IDs',
                      onTap: () => onNavigateTab(1),
                    ),
                    _QuickTile(
                      icon: Icons.schedule_rounded,
                      iconBg: AppColors.infoSoft,
                      iconColor: AppColors.info,
                      title: 'Track Status',
                      subtitle: '$activeCount active request${activeCount == 1 ? '' : 's'}',
                      onTap: () => onNavigateTab(2),
                    ),
                    _QuickTile(
                      icon: Icons.gpp_maybe_outlined,
                      iconBg: AppColors.amberSoft,
                      iconColor: AppColors.amberDark,
                      title: 'Report Issue',
                      subtitle: 'Blotter & Tanod',
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => ReportIncidentScreen(
                              controller: controller,
                              onGoToRequests: () => onNavigateTab(2),
                            ),
                          ),
                        );
                      },
                    ),
                    _QuickTile(
                      icon: Icons.badge_outlined,
                      iconBg: AppColors.primarySoft,
                      iconColor: AppColors.primary,
                      title: 'My Digital ID',
                      subtitle: resident?.residentCode ?? 'Verified ID',
                      onTap: () => onNavigateTab(3),
                    ),
                  ],
                ),

                const SizedBox(height: 22),

                // Active Request Header
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Active Request',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: AppColors.ink,
                        letterSpacing: -0.2,
                      ),
                    ),
                    TextButton(
                      onPressed: () => onNavigateTab(2),
                      style: TextButton.styleFrom(
                        minimumSize: const Size(48, 44),
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                      ),
                      child: const Text(
                        'View all →',
                        style: TextStyle(
                          color: AppColors.primary,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),

                if (activeReq != null)
                  _ActiveRequestCard(
                    request: activeReq,
                    onTap: () => onOpenRequestDetail(activeReq),
                  )
                else
                  FigmaCard(
                    borderColor: AppColors.primaryBorder,
                    borderWidth: 1.3,
                    padding: const EdgeInsets.all(16),
                    onTap: () => onNavigateTab(1),
                    child: Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: AppColors.primarySoft,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(Icons.check_circle_outline_rounded, color: AppColors.primary),
                        ),
                        const SizedBox(width: 12),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'No Active Requests',
                                style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.ink),
                              ),
                              SizedBox(height: 2),
                              Text(
                                'Need a Barangay Clearance or Certificate? Tap here to request online.',
                                style: TextStyle(fontSize: 12, color: AppColors.muted),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                const SizedBox(height: 14),

                // Barangay Advisory Card (1:1 match to Screens/02_Home_Dashboard.png)
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.primarySoft,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.primaryBorder),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'BARANGAY ADVISORY · LIVE PORTAL SYNC',
                        style: TextStyle(
                          color: AppColors.primary,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.6,
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Barangay Kay-Anlog Online E-Services Active',
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                          color: AppColors.ink,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Bring your Kay-Anlog Digital ID for priority lane at Window 2. Serving ${dash?.totalResidents ?? 0} registered residents across ${dash?.totalHouseholds ?? 0} households.',
                        style: const TextStyle(fontSize: 12, color: AppColors.muted, height: 1.42),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickTile extends StatelessWidget {
  const _QuickTile({
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return FigmaCard(
      padding: const EdgeInsets.all(15),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(icon, color: iconColor, size: 22),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w800,
                  color: AppColors.ink,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 11.5, color: AppColors.muted),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ActiveRequestCard extends StatelessWidget {
  const _ActiveRequestCard({required this.request, required this.onTap});

  final ServiceRequestModel request;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final progress = (request.progressStep / 3).clamp(0.32, 1.0);
    return FigmaCard(
      borderColor: AppColors.primaryBorder,
      borderWidth: 1.4,
      padding: const EdgeInsets.all(16),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  request.title,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: AppColors.ink,
                  ),
                ),
              ),
              StatusBadge(label: request.status),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            'Ref #${request.referenceNumber} · ${request.feeLabel}',
            style: const TextStyle(fontSize: 12, color: AppColors.muted),
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 7,
              backgroundColor: const Color(0xFFECF1ED),
              valueColor: const AlwaysStoppedAnimation<Color>(AppColors.primary),
            ),
          ),
        ],
      ),
    );
  }
}
