import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../data/models/models.dart';
import '../../../../data/repositories/app_controller.dart';
import '../../../../data/services/push_notification_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common_widgets.dart';

/// Maps a civic safety severity string (`danger`, `warning`, `info`, `ok`) to [StatusTone].
StatusTone toneForSafetyLevel(String level) {
  return switch (level.toLowerCase()) {
    'danger' => StatusTone.danger,
    'warning' => StatusTone.warning,
    'info' => StatusTone.info,
    _ => StatusTone.success,
  };
}

/// Returns `(softTint, borderColor, accentColor)` for a civic safety level while
/// preserving calm 60-30-10 surface hierarchy (neutral cards + disciplined semantic rails).
(Color, Color, Color) _semanticPalette(String level) {
  return switch (level.toLowerCase()) {
    'danger' => (AppColors.dangerSoft, AppColors.dangerBorder, AppColors.danger),
    'warning' => (AppColors.amberSoft, AppColors.amber, AppColors.amberDark),
    'info' => (AppColors.infoSoft, AppColors.borderStrong, AppColors.info),
    _ => (AppColors.primarySoft, AppColors.primaryBorder, AppColors.primary),
  };
}

Future<void> _launchExternalUrl(String? rawUrl) async {
  if (rawUrl == null || rawUrl.trim().isEmpty) return;
  final uri = Uri.tryParse(rawUrl.trim());
  if (uri == null || !(uri.isScheme('https') || uri.isScheme('http'))) return;
  await launchUrl(uri, mode: LaunchMode.externalApplication);
}

String _formatRelativeTimestamp(DateTime? dt) {
  if (dt == null) return 'Live telemetry';
  final local = dt.toLocal();
  final diff = DateTime.now().difference(local);
  if (diff.inMinutes < 1) return 'Updated just now';
  if (diff.inMinutes < 60) return 'Updated ${diff.inMinutes}m ago';
  if (diff.inHours < 24) return 'Updated ${diff.inHours}h ago';
  return 'Updated ${formatCompactDate(local)}';
}

/// Home screen alert highlight card for active `#WalangPasok` or emergency advisories.
///
/// Follows strict 60-30-10 discipline: crisp white neutral card surface (60%) with a
/// 4px left semantic accent rail and tinted icon tile (10%), avoiding loud full-card color floods.
class CivicAlertHighlightCard extends StatelessWidget {
  const CivicAlertHighlightCard({
    super.key,
    required this.advisories,
    required this.safety,
    required this.onTap,
  });

  final List<BarangayAdvisoryModel> advisories;
  final CivicSafetyModel? safety;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final top = advisories.isNotEmpty ? advisories.first : null;
    final severity = top?.severity ?? 'warning';
    final (tint, border, accent) = _semanticPalette(severity);
    final title = top?.title ??
        (safety?.suspensionNews.isNotEmpty == true
            ? safety!.suspensionNews.first.title
            : 'Calamba / Laguna Suspension Watch');
    final subtitle = top?.message ??
        'Possible local class suspension report detected. Tap to inspect official details & live sensors.';
    final badgeText = top?.severityLabel ?? 'Walang Pasok Watch';

    return FigmaCard(
      color: AppColors.surface,
      borderColor: border,
      borderWidth: 1.2,
      onTap: onTap,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 4px disciplined semantic rail
            Container(width: 4.5, color: accent),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: tint,
                            borderRadius: BorderRadius.circular(11),
                            border: Border.all(color: border.withValues(alpha: 0.7)),
                          ),
                          child: Icon(Icons.volume_up_outlined, color: accent, size: 20),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Wrap(
                                spacing: 6,
                                runSpacing: 4,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  StatusBadge(
                                    label: badgeText,
                                    tone: toneForSafetyLevel(severity),
                                  ),
                                  if (top?.isAutoSuggested == true)
                                    const StatusBadge(
                                      label: 'Auto-Detected',
                                      tone: StatusTone.success,
                                    ),
                                  if (advisories.length > 1)
                                    Text(
                                      '+${advisories.length - 1} more',
                                      style: AppText.badge.copyWith(color: accent),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 7),
                              Text(
                                title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: AppText.cardTitle.copyWith(fontWeight: FontWeight.w800),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                subtitle,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: AppText.caption.copyWith(color: AppColors.muted, height: 1.42),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.only(top: 9),
                      decoration: const BoxDecoration(
                        border: Border(top: BorderSide(color: AppColors.border)),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Inspect full advisory & live safety monitor',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppText.captionBold.copyWith(color: accent),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Icon(Icons.arrow_forward_rounded, size: 15, color: accent),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Home screen Live Civic Safety summary card with a structured 3-column tabular
/// telemetry bar (PAGASA Heat Index, Taal Vog AQI, USGS Seismic Monitor).
class CivicSafetySummaryCard extends StatelessWidget {
  const CivicSafetySummaryCard({
    super.key,
    required this.safety,
    required this.advisories,
    required this.totalResidents,
    required this.totalHouseholds,
    required this.onTap,
  });

  final CivicSafetyModel? safety;
  final List<BarangayAdvisoryModel> advisories;
  final int totalResidents;
  final int totalHouseholds;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final hasLive = safety != null && safety!.live;
    final overallTone = toneForSafetyLevel(safety?.overallLevel ?? 'ok');
    final (badgeBg, _, badgeFg) = _semanticPalette(safety?.overallLevel ?? 'ok');

    return FigmaCard(
      padding: EdgeInsets.zero,
      onTap: hasLive || advisories.isNotEmpty ? onTap : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 15, 16, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: hasLive ? badgeBg : AppColors.primarySoft,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        hasLive ? Icons.shield_outlined : Icons.verified_rounded,
                        color: hasLive ? badgeFg : AppColors.primary,
                        size: 18,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            hasLive ? 'KAY-ANLOG LIVE SAFETY MONITOR' : 'BARANGAY KAY-ANLOG ADVISORY',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.overline,
                          ),
                          if (hasLive) ...[
                            const SizedBox(height: 1),
                            Text(
                              _formatRelativeTimestamp(safety!.updatedAt),
                              style: AppText.badge.copyWith(
                                color: AppColors.hint,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (hasLive)
                      StatusBadge(
                        label: _shortOverallLabel(safety!.overallLevel),
                        tone: overallTone,
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                if (hasLive) ...[
                  Text(
                    safety!.overallLabel,
                    style: AppText.cardTitle.copyWith(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 12),
                  // 3-Column Live Telemetry Strip on calm neutral AppColors.canvas (60%)
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 6),
                    decoration: BoxDecoration(
                      color: AppColors.canvas,
                      borderRadius: BorderRadius.circular(13),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: IntrinsicHeight(
                      child: Row(
                        children: [
                          Expanded(
                            child: _HomeTelemetryCell(
                              glyph: _SensorGlyph.heat(
                                color: _semanticPalette(safety!.weatherLevel).$3,
                                size: 15,
                              ),
                              value: safety!.weatherAvailable && safety!.heatIndexC != null
                                  ? '${safety!.heatIndexC!.toStringAsFixed(0)}°C'
                                  : '--',
                              label: safety!.weatherAvailable ? safety!.heatCategory : 'Heat',
                              accent: _semanticPalette(safety!.weatherLevel).$3,
                            ),
                          ),
                          const VerticalDivider(width: 1, thickness: 1, color: AppColors.border),
                          Expanded(
                            child: _HomeTelemetryCell(
                              glyph: _SensorGlyph.air(
                                color: _semanticPalette(safety!.airLevel).$3,
                                size: 15,
                              ),
                              value: safety!.airAvailable && safety!.usAqi != null
                                  ? 'AQI ${safety!.usAqi}'
                                  : '--',
                              label: safety!.airAvailable
                                  ? safety!.airCategory.split('·').first.trim()
                                  : 'Air / Vog',
                              accent: _semanticPalette(safety!.airLevel).$3,
                            ),
                          ),
                          const VerticalDivider(width: 1, thickness: 1, color: AppColors.border),
                          Expanded(
                            child: _HomeTelemetryCell(
                              glyph: _SensorGlyph.seismic(
                                color: _semanticPalette(safety!.quakesLevel).$3,
                                size: 15,
                              ),
                              value: safety!.quakesAvailable
                                  ? (safety!.latestQuake != null
                                      ? 'M${safety!.latestQuake!.magnitude.toStringAsFixed(1)}'
                                      : 'Quiet')
                                  : '--',
                              label: safety!.latestQuake != null ? 'Nearby' : 'Seismic',
                              accent: _semanticPalette(safety!.quakesLevel).$3,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ] else ...[
                  const Text(
                    'Barangay Kay-Anlog Online E-Services Active',
                    style: AppText.cardTitle,
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Present your Digital Resident ID QR at Window 2 for priority certificate claiming.',
                    style: AppText.caption,
                  ),
                  if (totalResidents > 0 || totalHouseholds > 0) ...[
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _NeutralMetaPill(
                          icon: Icons.person_outline_rounded,
                          label: '$totalResidents Residents',
                        ),
                        _NeutralMetaPill(
                          icon: Icons.home_work_outlined,
                          label: '$totalHouseholds Households',
                        ),
                      ],
                    ),
                  ],
                ],
              ],
            ),
          ),
          if (hasLive || advisories.isNotEmpty)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
              decoration: const BoxDecoration(
                color: AppColors.canvas,
                border: Border(top: BorderSide(color: AppColors.border)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      advisories.isNotEmpty
                          ? '${advisories.length} active advisory · Open full safety monitor'
                          : 'PAGASA Heat, Taal Vog, USGS Quakes & Advisories',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.captionBold.copyWith(color: AppColors.primary),
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Icon(Icons.arrow_forward_rounded, size: 16, color: AppColors.primary),
                ],
              ),
            ),
        ],
      ),
    );
  }

  static String _shortOverallLabel(String level) {
    return switch (level.toLowerCase()) {
      'danger' => 'High Alert',
      'warning' => 'Advisory',
      'info' => 'Monitor',
      _ => 'Normal',
    };
  }
}

class _HomeTelemetryCell extends StatelessWidget {
  const _HomeTelemetryCell({
    required this.glyph,
    required this.value,
    required this.label,
    required this.accent,
  });

  final Widget glyph;
  final String value;
  final String label;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              glyph,
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.cardTitle.copyWith(
                    fontWeight: FontWeight.w800,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(color: accent, shape: BoxShape.circle),
              ),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.badge.copyWith(
                    color: AppColors.muted,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _NeutralMetaPill extends StatelessWidget {
  const _NeutralMetaPill({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: AppColors.canvas,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: AppColors.primary),
          const SizedBox(width: 5),
          Text(label, style: AppText.badge.copyWith(color: AppColors.ink)),
        ],
      ),
    );
  }
}

/// Opens the upgraded 60-30-10 Civic Safety, Official Advisories & `#WalangPasok` sheet.
///
/// Features a Deep Forest (30%) command header with live KPI telemetry strip,
/// clean neutral off-white canvas + crisp white cards (60%), visual PAGASA Heat Index
/// & US AQI scale bars, clickable official sources, and a sticky 24/7 Barangay Tanod
/// hotline action bar (10% primary accent).
void showCivicSafetyAlertSheet(
  BuildContext context,
  AppController controller, {
  PushTapEvent? incomingAlert,
}) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => _CivicSafetyAlertSheet(
      controller: controller,
      incomingAlert: incomingAlert,
    ),
  );
}

class _CivicSafetyAlertSheet extends StatefulWidget {
  const _CivicSafetyAlertSheet({
    required this.controller,
    this.incomingAlert,
  });

  final AppController controller;
  final PushTapEvent? incomingAlert;

  @override
  State<_CivicSafetyAlertSheet> createState() => _CivicSafetyAlertSheetState();
}

class _CivicSafetyAlertSheetState extends State<_CivicSafetyAlertSheet> {
  bool _refreshing = false;

  Future<void> _handleRefresh() async {
    if (_refreshing) return;
    HapticFeedback.selectionClick();
    setState(() => _refreshing = true);
    try {
      await widget.controller.refreshAll(silent: true);
    } finally {
      if (mounted) {
        setState(() => _refreshing = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final dash = widget.controller.dashboard;
        final safety = dash?.civicSafety;
        final rawAdvisories = dash?.advisories ?? const <BarangayAdvisoryModel>[];
        final tanodPhone = dash?.tanodPhone ?? '(049) 545-8120';

        // Prioritize the tapped advisory if it exists in the live list.
        final incomingAlert = widget.incomingAlert;
        final matchedAdvisory = incomingAlert?.advisoryId != null
            ? rawAdvisories
                .cast<BarangayAdvisoryModel?>()
                .firstWhere((a) => a?.id == incomingAlert!.advisoryId, orElse: () => null)
            : null;
        final advisories = matchedAdvisory != null
            ? [matchedAdvisory, ...rawAdvisories.where((a) => a.id != matchedAdvisory.id)]
            : rawAdvisories;

        final showIncomingBanner = incomingAlert != null &&
            matchedAdvisory == null &&
            (incomingAlert.title.isNotEmpty || incomingAlert.body.isNotEmpty);

        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: incomingAlert != null ? 0.88 : 0.84,
          minChildSize: 0.55,
          maxChildSize: 0.95,
          builder: (ctx, scrollController) => ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            child: Container(
              color: AppColors.canvas,
              child: Column(
                children: [
                  // 30% Structural Deep Forest Command Header
                  _SheetCommandHeader(
                    safety: safety,
                    advisoryCount: advisories.length,
                    refreshing: _refreshing,
                    onRefresh: _handleRefresh,
                    onClose: () => Navigator.of(context).maybePop(),
                  ),

                  // 60% Calm Neutral Canvas + Crisp White Elevated Cards
                  Expanded(
                    child: ListView(
                      controller: scrollController,
                      padding: const EdgeInsets.fromLTRB(18, 16, 18, 22),
                      children: [
                        // 1. Incoming Tapped Push Alert (if no matching DB advisory row yet)
                        if (showIncomingBanner) ...[
                          _IncomingPushAlertCard(alert: incomingAlert),
                          const SizedBox(height: 18),
                        ],

                        // 2. Official Barangay Advisories / All-Clear Card
                        _SectionHeader(
                          title: 'Official Advisories',
                          trailing: advisories.isNotEmpty
                              ? '${advisories.length} active'
                              : 'Auto-Monitored',
                        ),
                        const SizedBox(height: 10),
                        if (advisories.isNotEmpty)
                          ...advisories.map(
                            (adv) => Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: _AdvisoryDetailCard(
                                advisory: adv,
                                highlighted: matchedAdvisory?.id == adv.id,
                              ),
                            ),
                          )
                        else if (!showIncomingBanner) ...[
                          const _AllClearAdvisoryCard(),
                        ] else ...[
                          const _MonitoringNoteCard(),
                        ],

                        // 3. Live Environmental Sensors (PAGASA Heat, Taal Vog, USGS Seismic, News)
                        if (safety != null && safety.live) ...[
                          const SizedBox(height: 18),
                          const _SectionHeader(
                            title: 'Live Environmental Sensors',
                            trailing: 'Real-Time Feeds',
                          ),
                          const SizedBox(height: 10),
                          _WeatherHeatCard(safety: safety),
                          const SizedBox(height: 12),
                          _TaalVogAirCard(safety: safety),
                          const SizedBox(height: 12),
                          _SeismicMonitorCard(safety: safety),
                          if (safety.suspensionNews.isNotEmpty) ...[
                            const SizedBox(height: 12),
                            _SuspensionNewsCard(items: safety.suspensionNews),
                          ],
                        ],
                      ],
                    ),
                  ),

                  // Pinned 10% Primary Accent Emergency Action Bar
                  Container(
                    decoration: const BoxDecoration(
                      color: AppColors.surface,
                      border: Border(top: BorderSide(color: AppColors.border)),
                    ),
                    padding: const EdgeInsets.fromLTRB(18, 12, 18, 14),
                    child: SafeArea(
                      top: false,
                      child: SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: () {
                            HapticFeedback.selectionClick();
                            final digits = tanodPhone.replaceAll(RegExp(r'[^0-9+]'), '');
                            launchUrl(Uri.parse('tel:$digits'));
                          },
                          icon: const Icon(Icons.phone_in_talk_rounded, size: 19),
                          label: Text('Call 24/7 Barangay Tanod ($tanodPhone)'),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _SheetCommandHeader extends StatelessWidget {
  const _SheetCommandHeader({
    required this.safety,
    required this.advisoryCount,
    required this.refreshing,
    required this.onRefresh,
    required this.onClose,
  });

  final CivicSafetyModel? safety;
  final int advisoryCount;
  final bool refreshing;
  final VoidCallback onRefresh;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final hasLive = safety != null && safety!.live;
    final overallLevel = safety?.overallLevel ?? 'ok';
    final statusDotColor = switch (overallLevel.toLowerCase()) {
      'danger' => const Color(0xFFF87171),
      'warning' => const Color(0xFFFBBF24),
      'info' => const Color(0xFF93C5FD),
      _ => const Color(0xFF6EE7B7),
    };

    return Container(
      color: AppColors.deepForest,
      padding: const EdgeInsets.fromLTRB(18, 10, 14, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.onDark.withValues(alpha: 0.28),
                borderRadius: BorderRadius.circular(99),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 7,
                          height: 7,
                          decoration: BoxDecoration(
                            color: statusDotColor,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 7),
                        Flexible(
                          child: Text(
                            hasLive
                                ? safety!.overallLabel.toUpperCase()
                                : 'KAY-ANLOG LIVE SAFETY MONITOR',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.overline.copyWith(
                              color: AppColors.onDarkMuted,
                              letterSpacing: 0.6,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Civic Safety & Advisories',
                      style: AppText.pageTitle.copyWith(color: AppColors.onDark),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        const Icon(
                          Icons.location_on_outlined,
                          size: 13,
                          color: AppColors.onDarkSubtle,
                        ),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            '${safety?.location ?? 'Barangay Kay-Anlog, Calamba City'} · ${_formatRelativeTimestamp(safety?.updatedAt)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.caption.copyWith(color: AppColors.onDarkSubtle),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _HeaderIconButton(
                tooltip: 'Refresh safety telemetry',
                onTap: onRefresh,
                child: refreshing
                    ? const SizedBox(
                        width: 17,
                        height: 17,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.onDark,
                        ),
                      )
                    : const Icon(Icons.refresh_rounded, color: AppColors.onDark, size: 20),
              ),
              const SizedBox(width: 6),
              _HeaderIconButton(
                tooltip: 'Close',
                onTap: onClose,
                child: const Icon(Icons.close_rounded, color: AppColors.onDark, size: 20),
              ),
            ],
          ),

          if (hasLive) ...[
            const SizedBox(height: 14),
            // Compact dark-forest 3-column live KPI strip
            Container(
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
              decoration: BoxDecoration(
                color: AppColors.forest,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.onDark.withValues(alpha: 0.12)),
              ),
              child: IntrinsicHeight(
                child: Row(
                  children: [
                    Expanded(
                      child: _HeaderKpiTile(
                        label: 'HEAT INDEX',
                        value: safety!.weatherAvailable && safety!.heatIndexC != null
                            ? '${safety!.heatIndexC!.toStringAsFixed(0)}°C'
                            : '--',
                        sublabel: safety!.weatherAvailable ? safety!.heatCategory : 'Offline',
                        dotColor: _darkDotColor(safety!.weatherLevel),
                      ),
                    ),
                    VerticalDivider(
                      width: 1,
                      thickness: 1,
                      color: AppColors.onDark.withValues(alpha: 0.14),
                    ),
                    Expanded(
                      child: _HeaderKpiTile(
                        label: 'TAAL VOG / AQI',
                        value: safety!.airAvailable && safety!.usAqi != null
                            ? '${safety!.usAqi}'
                            : '--',
                        sublabel: safety!.airAvailable
                            ? safety!.airCategory.split('·').first.trim()
                            : 'Offline',
                        dotColor: _darkDotColor(safety!.airLevel),
                      ),
                    ),
                    VerticalDivider(
                      width: 1,
                      thickness: 1,
                      color: AppColors.onDark.withValues(alpha: 0.14),
                    ),
                    Expanded(
                      child: _HeaderKpiTile(
                        label: 'SEISMIC',
                        value: safety!.quakesAvailable
                            ? (safety!.latestQuake != null
                                ? 'M${safety!.latestQuake!.magnitude.toStringAsFixed(1)}'
                                : 'Quiet')
                            : '--',
                        sublabel: safety!.earthquakes.isEmpty
                            ? '180 km radius'
                            : '${safety!.earthquakes.length} logged',
                        dotColor: _darkDotColor(safety!.quakesLevel),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  static Color _darkDotColor(String level) {
    return switch (level.toLowerCase()) {
      'danger' => const Color(0xFFF87171),
      'warning' => const Color(0xFFFBBF24),
      'info' => const Color(0xFF93C5FD),
      _ => const Color(0xFF6EE7B7),
    };
  }
}

class _HeaderIconButton extends StatelessWidget {
  const _HeaderIconButton({
    required this.tooltip,
    required this.onTap,
    required this.child,
  });

  final String tooltip;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: tooltip,
      child: Material(
        color: AppColors.onDark.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: SizedBox(width: 44, height: 44, child: Center(child: child)),
        ),
      ),
    );
  }
}

class _HeaderKpiTile extends StatelessWidget {
  const _HeaderKpiTile({
    required this.label,
    required this.value,
    required this.sublabel,
    required this.dotColor,
  });

  final String label;
  final String value;
  final String sublabel;
  final Color dotColor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppText.badge.copyWith(
              fontSize: 10,
              color: AppColors.onDarkMuted,
              letterSpacing: 0.45,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppText.appBar.copyWith(
              color: AppColors.onDark,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 2),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
              ),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  sublabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.badge.copyWith(
                    color: AppColors.onDarkSubtle,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, required this.trailing});

  final String title;
  final String trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(child: Text(title, style: AppText.section)),
        Text(
          trailing,
          style: AppText.badge.copyWith(
            color: AppColors.muted,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class _IncomingPushAlertCard extends StatelessWidget {
  const _IncomingPushAlertCard({required this.alert});

  final PushTapEvent alert;

  @override
  Widget build(BuildContext context) {
    final severity = alert.severity ?? (alert.urgent ? 'danger' : 'info');
    final (tint, border, accent) = _semanticPalette(severity);

    return FigmaCard(
      color: AppColors.surface,
      borderColor: border,
      borderWidth: 1.4,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(width: 5, color: accent),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 6,
                      runSpacing: 5,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        StatusBadge(
                          label: alert.urgent ? 'Urgent Alert' : 'Barangay Alert',
                          tone: toneForSafetyLevel(severity),
                        ),
                        const StatusBadge(
                          label: 'Live Push',
                          tone: StatusTone.success,
                        ),
                      ],
                    ),
                    const SizedBox(height: 11),
                    Text(
                      alert.title,
                      style: AppText.appBar.copyWith(fontSize: 17, height: 1.26),
                    ),
                    if (alert.body.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(
                        alert.body,
                        style: AppText.body.copyWith(fontSize: 13.5, height: 1.5),
                      ),
                    ],
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      decoration: BoxDecoration(
                        color: tint,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.verified_user_outlined, size: 15, color: accent),
                          const SizedBox(width: 7),
                          Expanded(
                            child: Text(
                              'Barangay Kay-Anlog Automated Safety Monitor · Calamba City',
                              style: AppText.badge.copyWith(
                                color: accent,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AdvisoryDetailCard extends StatelessWidget {
  const _AdvisoryDetailCard({
    required this.advisory,
    this.highlighted = false,
  });

  final BarangayAdvisoryModel advisory;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final (tint, border, accent) = _semanticPalette(advisory.severity);

    return FigmaCard(
      color: AppColors.surface,
      borderColor: highlighted ? accent : border,
      borderWidth: highlighted ? 1.5 : 1.1,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(width: 4.5, color: accent),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(15),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 6,
                      runSpacing: 5,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        StatusBadge(
                          label: advisory.severityLabel,
                          tone: toneForSafetyLevel(advisory.severity),
                        ),
                        if (advisory.isAutoSuggested)
                          const StatusBadge(
                            label: 'Auto-Detected',
                            tone: StatusTone.success,
                          ),
                        Text(
                          advisory.categoryLabel,
                          style: AppText.badge.copyWith(color: accent),
                        ),
                      ],
                    ),
                    const SizedBox(height: 9),
                    Text(
                      advisory.title,
                      style: AppText.section.copyWith(height: 1.28),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      advisory.message,
                      style: AppText.body.copyWith(height: 1.48),
                    ),
                    if ((advisory.affectedScope ?? '').isNotEmpty ||
                        (advisory.sourceLabel ?? '').isNotEmpty ||
                        advisory.publishedAt != null) ...[
                      const SizedBox(height: 11),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        decoration: BoxDecoration(
                          color: AppColors.canvas,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if ((advisory.affectedScope ?? '').isNotEmpty)
                              Text(
                                'Scope: ${advisory.affectedScope}',
                                style: AppText.captionBold.copyWith(color: AppColors.ink),
                              ),
                            if ((advisory.sourceLabel ?? '').isNotEmpty || advisory.publishedAt != null) ...[
                              if ((advisory.affectedScope ?? '').isNotEmpty) const SizedBox(height: 2),
                              Text(
                                [
                                  if ((advisory.sourceLabel ?? '').isNotEmpty) 'Source: ${advisory.sourceLabel}',
                                  if (advisory.publishedAt != null) formatShortDate(advisory.publishedAt),
                                ].join(' · '),
                                style: AppText.caption,
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                    if ((advisory.sourceUrl ?? '').trim().isNotEmpty) ...[
                      const SizedBox(height: 10),
                      InkWell(
                        borderRadius: BorderRadius.circular(9),
                        onTap: () => _launchExternalUrl(advisory.sourceUrl),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                          decoration: BoxDecoration(
                            color: tint,
                            borderRadius: BorderRadius.circular(9),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'Open official source',
                                style: AppText.captionBold.copyWith(color: accent),
                              ),
                              const SizedBox(width: 5),
                              Icon(Icons.arrow_forward_rounded, size: 14, color: accent),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AllClearAdvisoryCard extends StatelessWidget {
  const _AllClearAdvisoryCard();

  @override
  Widget build(BuildContext context) {
    return FigmaCard(
      padding: const EdgeInsets.all(15),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppColors.primarySoft,
              borderRadius: BorderRadius.circular(11),
            ),
            child: const Icon(
              Icons.check_circle_outline_rounded,
              color: AppColors.primary,
              size: 21,
            ),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('No Active Suspensions or Advisories', style: AppText.cardTitle),
                SizedBox(height: 3),
                Text(
                  'Automatic monitoring is active 24/7 for #WalangPasok announcements, PAGASA heat alerts, Taal Vog, and nearby earthquakes.',
                  style: AppText.caption,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MonitoringNoteCard extends StatelessWidget {
  const _MonitoringNoteCard();

  @override
  Widget build(BuildContext context) {
    return FigmaCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          const Icon(Icons.verified_rounded, color: AppColors.primary, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'No other active advisories posted for Barangay Kay-Anlog right now.',
              style: AppText.caption.copyWith(color: AppColors.ink),
            ),
          ),
        ],
      ),
    );
  }
}

class _WeatherHeatCard extends StatelessWidget {
  const _WeatherHeatCard({required this.safety});

  final CivicSafetyModel safety;

  @override
  Widget build(BuildContext context) {
    final (tint, _, accent) = _semanticPalette(safety.weatherLevel);
    final heat = safety.heatIndexC;
    // PAGASA Heat Index visual gauge: 24°C -> 52°C
    final gaugeProgress = heat != null ? ((heat - 24.0) / 28.0).clamp(0.06, 1.0) : 0.0;

    return FigmaCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: tint,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Center(child: _SensorGlyph.heat(color: accent, size: 18)),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Weather & PAGASA Heat Index', style: AppText.cardTitle),
                    Text('Open-Meteo · Calamba City', style: AppText.caption),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              StatusBadge(
                label: safety.heatCategory,
                tone: toneForSafetyLevel(safety.weatherLevel),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (safety.weatherAvailable) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  '${safety.heatIndexC?.toStringAsFixed(1) ?? '-'}°C',
                  style: AppText.metric.copyWith(fontSize: 28, color: AppColors.ink),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 3),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Feels like · ${safety.conditionLabel.isNotEmpty ? safety.conditionLabel : 'Live'}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.captionBold,
                        ),
                        Text(
                          'Actual ${safety.temperatureC?.toStringAsFixed(1) ?? '-'}°C · Peak ${safety.peakHeatIndexC?.toStringAsFixed(1) ?? '-'}°C',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.caption,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _SensorScaleBar(
              progress: gaugeProgress,
              activeColor: accent,
              leftLabel: '<27° Normal',
              midLabel: '33° Caution',
              rightLabel: '42°+ Danger',
            ),
            const SizedBox(height: 12),
            _ThreeMetricRow(
              items: [
                ('Rain Chance', '${safety.rainProbabilityPct}%'),
                ('Rainfall', '${safety.rainMm.toStringAsFixed(1)} mm'),
                ('Wind Gusts', '${safety.windGustsKmh.toStringAsFixed(1)} km/h'),
              ],
            ),
            if (safety.heatGuidance.isNotEmpty) ...[
              const SizedBox(height: 10),
              _GuidanceBanner(text: safety.heatGuidance, accent: accent, tint: tint),
            ],
          ] else
            const Text('Weather sensor temporarily unavailable.', style: AppText.caption),
        ],
      ),
    );
  }
}

class _TaalVogAirCard extends StatelessWidget {
  const _TaalVogAirCard({required this.safety});

  final CivicSafetyModel safety;

  @override
  Widget build(BuildContext context) {
    final (tint, _, accent) = _semanticPalette(safety.airLevel);
    final aqi = safety.usAqi;
    final gaugeProgress = aqi != null ? (aqi / 220.0).clamp(0.06, 1.0) : 0.0;

    return FigmaCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: tint,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Center(child: _SensorGlyph.air(color: accent, size: 18)),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Taal Vog & Air Quality', style: AppText.cardTitle),
                    Text('US AQI · Volcanic SO₂ & Particulates', style: AppText.caption),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              StatusBadge(
                label: safety.airCategory.split('·').first.trim(),
                tone: toneForSafetyLevel(safety.airLevel),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (safety.airAvailable) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  'AQI ${aqi ?? 0}',
                  style: AppText.metric.copyWith(fontSize: 26, color: AppColors.ink),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 3),
                    child: Text(
                      safety.airCategory,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.captionBold.copyWith(color: AppColors.muted),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _SensorScaleBar(
              progress: gaugeProgress,
              activeColor: accent,
              leftLabel: '0–50 Good',
              midLabel: '100 Sensitive',
              rightLabel: '150+ High',
            ),
            const SizedBox(height: 12),
            _ThreeMetricRow(
              items: [
                ('PM2.5', '${safety.pm25?.toStringAsFixed(1) ?? '-'} µg'),
                ('PM10', '${safety.pm10?.toStringAsFixed(1) ?? '-'} µg'),
                ('SO₂ Vog', '${safety.so2?.toStringAsFixed(1) ?? '-'} µg'),
              ],
            ),
            if (safety.airGuidance.isNotEmpty) ...[
              const SizedBox(height: 10),
              _GuidanceBanner(text: safety.airGuidance, accent: accent, tint: tint),
            ],
          ] else
            const Text('Air quality feed temporarily unavailable.', style: AppText.caption),
        ],
      ),
    );
  }
}

class _SeismicMonitorCard extends StatelessWidget {
  const _SeismicMonitorCard({required this.safety});

  final CivicSafetyModel safety;

  @override
  Widget build(BuildContext context) {
    final (tint, _, accent) = _semanticPalette(safety.quakesLevel);

    return FigmaCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: tint,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Center(child: _SensorGlyph.seismic(color: accent, size: 18)),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Nearby Seismic Monitor (USGS)', style: AppText.cardTitle),
                    Text('M2.5+ within 180 km · Past 14 days', style: AppText.caption),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              StatusBadge(
                label: safety.earthquakes.isEmpty ? 'Quiet' : '${safety.earthquakes.length} logged',
                tone: toneForSafetyLevel(safety.quakesLevel),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (safety.earthquakes.isEmpty)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.canvas,
                borderRadius: BorderRadius.circular(11),
                border: Border.all(color: AppColors.border),
              ),
              child: const Row(
                children: [
                  Icon(Icons.check_circle_outline_rounded, size: 17, color: AppColors.primary),
                  SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      'No M2.5+ earthquakes detected within 180 km in the past 14 days.',
                      style: AppText.caption,
                    ),
                  ),
                ],
              ),
            )
          else
            Column(
              children: List.generate(safety.earthquakes.length, (i) {
                final eq = safety.earthquakes[i];
                final isStrong = eq.magnitude >= 4.5;
                final eqTint = isStrong ? AppColors.dangerSoft : AppColors.amberSoft;
                final eqColor = isStrong ? AppColors.danger : AppColors.amberDark;
                final hasUrl = (eq.url ?? '').trim().isNotEmpty;

                return Padding(
                  padding: EdgeInsets.only(bottom: i == safety.earthquakes.length - 1 ? 0 : 8),
                  child: Material(
                    color: AppColors.canvas,
                    borderRadius: BorderRadius.circular(12),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: hasUrl ? () => _launchExternalUrl(eq.url) : null,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 10),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                              decoration: BoxDecoration(
                                color: eqTint,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                'M${eq.magnitude.toStringAsFixed(1)}',
                                style: AppText.captionBold.copyWith(
                                  color: eqColor,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    eq.place,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppText.captionBold,
                                  ),
                                  const SizedBox(height: 1),
                                  Text(
                                    [
                                      if (eq.distanceKm != null) '${eq.distanceKm} km away',
                                      eq.occurredHuman,
                                    ].join(' · '),
                                    style: AppText.caption,
                                  ),
                                ],
                              ),
                            ),
                            if (hasUrl) ...[
                              const SizedBox(width: 6),
                              const Icon(Icons.chevron_right_rounded, size: 18, color: AppColors.hint),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ),
        ],
      ),
    );
  }
}

class _SuspensionNewsCard extends StatelessWidget {
  const _SuspensionNewsCard({required this.items});

  final List<SuspensionNewsModel> items;

  @override
  Widget build(BuildContext context) {
    return FigmaCard(
      color: AppColors.surface,
      borderColor: AppColors.amber,
      borderWidth: 1.2,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(width: 4.5, color: AppColors.amber),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(15),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: AppColors.amberSoft,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(Icons.volume_up_outlined, color: AppColors.amberDark, size: 18),
                        ),
                        const SizedBox(width: 10),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Detected Walang Pasok News', style: AppText.cardTitle),
                              Text('Calamba & Laguna official news feeds', style: AppText.caption),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    ...List.generate(items.length, (i) {
                      final item = items[i];
                      final hasUrl = (item.url ?? '').trim().isNotEmpty;
                      return Padding(
                        padding: EdgeInsets.only(bottom: i == items.length - 1 ? 0 : 8),
                        child: Material(
                          color: AppColors.canvas,
                          borderRadius: BorderRadius.circular(11),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(11),
                            onTap: hasUrl ? () => _launchExternalUrl(item.url) : null,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 10),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(11),
                                border: Border.all(color: AppColors.border),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          item.title,
                                          style: AppText.captionBold.copyWith(height: 1.35),
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          '${item.source} · ${item.publishedHuman}',
                                          style: AppText.caption,
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (hasUrl) ...[
                                    const SizedBox(width: 6),
                                    const Icon(Icons.chevron_right_rounded, size: 18, color: AppColors.amberDark),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    }),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SensorScaleBar extends StatelessWidget {
  const _SensorScaleBar({
    required this.progress,
    required this.activeColor,
    required this.leftLabel,
    required this.midLabel,
    required this.rightLabel,
  });

  final double progress;
  final Color activeColor;
  final String leftLabel;
  final String midLabel;
  final String rightLabel;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(99),
          child: SizedBox(
            height: 7,
            child: Stack(
              fit: StackFit.expand,
              children: [
                const ColoredBox(color: AppColors.surfaceMuted),
                FractionallySizedBox(
                  alignment: Alignment.centerLeft,
                  widthFactor: progress.clamp(0.04, 1.0),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: activeColor,
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 5),
        Row(
          children: [
            Expanded(
              child: Text(
                leftLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.start,
                style: AppText.badge.copyWith(fontSize: 10, color: AppColors.hint),
              ),
            ),
            const SizedBox(width: 4),
            Expanded(
              child: Text(
                midLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: AppText.badge.copyWith(fontSize: 10, color: AppColors.hint),
              ),
            ),
            const SizedBox(width: 4),
            Expanded(
              child: Text(
                rightLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.end,
                style: AppText.badge.copyWith(fontSize: 10, color: AppColors.hint),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _ThreeMetricRow extends StatelessWidget {
  const _ThreeMetricRow({required this.items});

  final List<(String, String)> items;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
      decoration: BoxDecoration(
        color: AppColors.canvas,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: IntrinsicHeight(
        child: Row(
          children: [
            for (var i = 0; i < items.length; i++) ...[
              if (i > 0)
                const VerticalDivider(width: 1, thickness: 1, color: AppColors.border),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        items[i].$2,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.captionBold.copyWith(
                          fontSize: 13,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        items[i].$1,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.badge.copyWith(
                          fontSize: 10.5,
                          color: AppColors.muted,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _GuidanceBanner extends StatelessWidget {
  const _GuidanceBanner({
    required this.text,
    required this.accent,
    required this.tint,
  });

  final String text;
  final Color accent;
  final Color tint;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
      decoration: BoxDecoration(
        color: tint,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        text,
        style: AppText.caption.copyWith(
          color: AppColors.ink,
          fontWeight: FontWeight.w500,
          height: 1.4,
        ),
      ),
    );
  }
}

/// Custom minimalist 1.8px-stroke vector sensor icons drawn in pure Dart
/// so Shorebird OTA patches render razor-sharp meteorological/air/seismic glyphs
/// without relying on font glyphs absent from the base release APK.
class _SensorGlyph extends StatelessWidget {
  const _SensorGlyph._({
    required this.kind,
    required this.color,
    required this.size,
  });

  const _SensorGlyph.heat({required Color color, double size = 18})
      : this._(kind: _SensorGlyphKind.heat, color: color, size: size);

  const _SensorGlyph.air({required Color color, double size = 18})
      : this._(kind: _SensorGlyphKind.air, color: color, size: size);

  const _SensorGlyph.seismic({required Color color, double size = 18})
      : this._(kind: _SensorGlyphKind.seismic, color: color, size: size);

  final _SensorGlyphKind kind;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _SensorGlyphPainter(kind: kind, color: color),
      ),
    );
  }
}

enum _SensorGlyphKind { heat, air, seismic }

class _SensorGlyphPainter extends CustomPainter {
  const _SensorGlyphPainter({required this.kind, required this.color});

  final _SensorGlyphKind kind;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = (s * 0.1).clamp(1.5, 2.0)
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    switch (kind) {
      case _SensorGlyphKind.heat:
        // Thermometer stem + bulb
        final cx = s * 0.5;
        final stemRect = RRect.fromRectAndRadius(
          Rect.fromLTWH(cx - s * 0.13, s * 0.1, s * 0.26, s * 0.56),
          Radius.circular(s * 0.13),
        );
        canvas.drawRRect(stemRect, stroke);
        canvas.drawCircle(Offset(cx, s * 0.74), s * 0.18, stroke);
        final fill = Paint()
          ..color = color
          ..style = PaintingStyle.fill;
        canvas.drawCircle(Offset(cx, s * 0.74), s * 0.08, fill);
        canvas.drawLine(Offset(cx, s * 0.42), Offset(cx, s * 0.66), stroke);

      case _SensorGlyphKind.air:
        // Three wind flow lines with subtle curls
        final p1 = Path()
          ..moveTo(s * 0.12, s * 0.34)
          ..lineTo(s * 0.68, s * 0.34)
          ..arcToPoint(
            Offset(s * 0.68, s * 0.14),
            radius: Radius.circular(s * 0.1),
            clockwise: false,
          );
        final p2 = Path()
          ..moveTo(s * 0.12, s * 0.55)
          ..lineTo(s * 0.84, s * 0.55)
          ..arcToPoint(
            Offset(s * 0.84, s * 0.38),
            radius: Radius.circular(s * 0.09),
            clockwise: false,
          );
        final p3 = Path()
          ..moveTo(s * 0.12, s * 0.75)
          ..lineTo(s * 0.58, s * 0.75)
          ..arcToPoint(
            Offset(s * 0.58, s * 0.9),
            radius: Radius.circular(s * 0.08),
            clockwise: true,
          );
        canvas.drawPath(p1, stroke);
        canvas.drawPath(p2, stroke);
        canvas.drawPath(p3, stroke);

      case _SensorGlyphKind.seismic:
        // Crisp seismograph pulse waveform
        final wave = Path()
          ..moveTo(s * 0.08, s * 0.54)
          ..lineTo(s * 0.26, s * 0.54)
          ..lineTo(s * 0.37, s * 0.22)
          ..lineTo(s * 0.52, s * 0.82)
          ..lineTo(s * 0.66, s * 0.36)
          ..lineTo(s * 0.76, s * 0.54)
          ..lineTo(s * 0.92, s * 0.54);
        canvas.drawPath(wave, stroke);
    }
  }

  @override
  bool shouldRepaint(covariant _SensorGlyphPainter oldDelegate) =>
      oldDelegate.kind != kind || oldDelegate.color != color;
}
