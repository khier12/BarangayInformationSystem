import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../data/models/models.dart';
import '../../../../data/repositories/app_controller.dart';
import '../../../../data/services/push_notification_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../home/views/home_screen.dart';
import '../../profile/views/profile_screen.dart';
import '../../requests/views/requests_screen.dart';
import '../../services/views/services_screen.dart';

class MainShell extends StatefulWidget {
  const MainShell({super.key, required this.controller});

  final AppController controller;

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> with WidgetsBindingObserver {
  int _tabIndex = 0;
  bool _isForeground = true;
  bool _syncing = false;
  bool _handlingNotificationTap = false;
  DateTime? _lastSyncAt;
  Timer? _syncTimer;
  Duration? _currentPollInterval;
  StreamSubscription<PushTapEvent>? _pushTapSub;
  StreamSubscription<PushTapEvent>? _foregroundPushSub;
  Map<int, String> _knownRequestStatuses = const {};
  Set<int> _knownAdvisoryIds = const {};
  bool _hasSeededAdvisories = false;

  static const _activePollInterval = Duration(seconds: 5);
  static const _idlePollInterval = Duration(seconds: 25);
  static const _tabSwitchCooldown = Duration(seconds: 2);

  bool get _hasActiveTrackedItems {
    final hasActiveRequest = widget.controller.requests.any(
      (r) =>
          r.status == 'Pending' ||
          r.status == 'Awaiting Payment' ||
          r.isForPickup ||
          r.hasActiveBlotter,
    );
    final hasActiveIncident = widget.controller.incidents.any(
      (i) => i.status != 'Resolved' && i.status != 'Closed',
    );
    return hasActiveRequest || hasActiveIncident;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _knownRequestStatuses = {
      for (final r in widget.controller.requests) r.id: r.status,
    };
    if (widget.controller.dashboard != null) {
      _knownAdvisoryIds = {
        for (final a in widget.controller.dashboard!.advisories) a.id,
      };
      _hasSeededAdvisories = true;
    }
    widget.controller.addListener(_onControllerUpdated);
    _pushTapSub = PushNotificationService.instance.onNotificationTapped.listen(
      (event) => unawaited(_handleNotificationTap(event)),
    );
    _foregroundPushSub = PushNotificationService.instance.onForegroundNotification.listen(
      _handleForegroundPush,
    );
    _configurePollTimer();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _syncIfActive(force: true);
      final pendingTap = PushNotificationService.instance.consumePendingTapEvent();
      if (pendingTap != null) {
        unawaited(_handleNotificationTap(pendingTap));
      } else {
        checkAndPromptAppUpdate(context, widget.controller);
      }
    });
  }

  @override
  void dispose() {
    _syncTimer?.cancel();
    _pushTapSub?.cancel();
    _foregroundPushSub?.cancel();
    widget.controller.removeListener(_onControllerUpdated);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _handleForegroundPush(PushTapEvent event) {
    if (!mounted) return;
    if (!(ModalRoute.of(context)?.isCurrent ?? true)) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 6),
          backgroundColor: event.urgent ? AppColors.danger : AppColors.deepForest,
          content: Text(
            event.body.isNotEmpty ? '${event.title}\n${event.body}' : event.title,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
          ),
          action: SnackBarAction(
            label: 'View',
            textColor: AppColors.onDark,
            onPressed: () => unawaited(_handleNotificationTap(event)),
          ),
        ),
      );
  }

  Future<void> _handleNotificationTap(PushTapEvent event) async {
    if (!mounted || _handlingNotificationTap) return;
    _handlingNotificationTap = true;

    try {
      if (event.urgent) {
        HapticFeedback.mediumImpact();
      } else {
        HapticFeedback.selectionClick();
      }

      if (event.isServiceRequest) {
        if (_tabIndex != 2) {
          setState(() => _tabIndex = 2);
        }
        await widget.controller.refreshAll(silent: true);
        if (!mounted) return;
        final match = event.requestId != null
            ? widget.controller.requests
                .cast<ServiceRequestModel?>()
                .firstWhere((r) => r?.id == event.requestId, orElse: () => null)
            : null;
        if (match != null) {
          showRequestDetailSheet(context, widget.controller, match);
        }
        return;
      }

      if (event.isIncidentReport) {
        if (_tabIndex != 2) {
          setState(() => _tabIndex = 2);
        }
        await widget.controller.refreshAll(silent: true);
        if (!mounted) return;
        final match = event.incidentId != null
            ? widget.controller.incidents
                .cast<IncidentReportModel?>()
                .firstWhere((i) => i?.id == event.incidentId, orElse: () => null)
            : null;
        if (match != null) {
          showIncidentDetailSheet(context, widget.controller, match);
        }
        return;
      }

      // Civic advisory, #WalangPasok, or emergency alert -> jump to Home and open alert modal immediately.
      if (_tabIndex != 0) {
        setState(() => _tabIndex = 0);
      }
      unawaited(widget.controller.refreshAll(silent: true));
      if (!mounted) return;
      showCivicSafetyAlertSheet(context, widget.controller, incomingAlert: event);
    } finally {
      _handlingNotificationTap = false;
    }
  }

  void _configurePollTimer() {
    final desiredInterval = _hasActiveTrackedItems ? _activePollInterval : _idlePollInterval;
    if (_currentPollInterval == desiredInterval && _syncTimer != null) return;
    _syncTimer?.cancel();
    _currentPollInterval = desiredInterval;
    _syncTimer = Timer.periodic(
      desiredInterval,
      (_) {
        // Poll while viewing live-status tabs (Home or Requests) so approvals appear immediately.
        if (_tabIndex == 0 || _tabIndex == 2) {
          _syncIfActive(force: true);
        }
      },
    );
  }

  void _onControllerUpdated() {
    if (!mounted) return;
    _configurePollTimer();

    final nextStatuses = {
      for (final r in widget.controller.requests) r.id: r.status,
    };

    if (_knownRequestStatuses.isNotEmpty) {
      for (final req in widget.controller.requests) {
        final prev = _knownRequestStatuses[req.id];
        if (prev != null && prev != req.status) {
          final msg = switch (req.status) {
            'Awaiting Payment' => '${req.title} approved! You can now settle the fee.',
            'Completed' => req.isCertificate
                ? '${req.title} is ready! Your certificate has been issued.'
                : 'Your blotter request has been recorded.',
            'Declined' => '${req.title} was declined by barangay staff.',
            _ => null,
          };
          if (msg != null && (ModalRoute.of(context)?.isCurrent ?? true)) {
            ScaffoldMessenger.of(context)
              ..hideCurrentSnackBar()
              ..showSnackBar(SnackBar(content: Text(msg)));
          }
          break;
        }
      }
    }

    _knownRequestStatuses = nextStatuses;

    final currentAdvisories = widget.controller.dashboard?.advisories ?? const [];
    if (!_hasSeededAdvisories && widget.controller.dashboard != null) {
      _knownAdvisoryIds = {for (final a in currentAdvisories) a.id};
      _hasSeededAdvisories = true;
    } else if (_hasSeededAdvisories) {
      for (final adv in currentAdvisories) {
        if (!_knownAdvisoryIds.contains(adv.id)) {
          if (ModalRoute.of(context)?.isCurrent ?? true) {
            ScaffoldMessenger.of(context)
              ..hideCurrentSnackBar()
              ..showSnackBar(
                SnackBar(
                  content: Text('${adv.severityLabel}: ${adv.title}'),
                  backgroundColor: adv.isUrgent ? AppColors.danger : AppColors.deepForest,
                ),
              );
          }
          break;
        }
      }
      _knownAdvisoryIds = {for (final a in currentAdvisories) a.id};
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _isForeground = state == AppLifecycleState.resumed;
    if (_isForeground) {
      _syncIfActive(force: true);
      if (mounted) {
        checkAndPromptAppUpdate(context, widget.controller);
      }
    }
  }

  Future<void> _syncIfActive({bool force = false}) async {
    if (!mounted || !_isForeground || _syncing || !widget.controller.isVerifiedResident) return;
    if (!force && _lastSyncAt != null && DateTime.now().difference(_lastSyncAt!) < _tabSwitchCooldown) {
      return;
    }

    _syncing = true;
    try {
      await widget.controller.refreshAll(silent: true);
      _lastSyncAt = DateTime.now();
    } finally {
      _syncing = false;
    }
  }

  void _selectTab(int index) {
    final switched = index != _tabIndex;
    if (switched) {
      HapticFeedback.selectionClick();
    }
    setState(() => _tabIndex = index);
    if (index == 0 || index == 2) {
      _syncIfActive(force: switched);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final awaitingPay = widget.controller.requests.any((r) => r.isAwaitingPayment);
        final activeRequests = widget.controller.requests
            .where((r) => r.status == 'Pending' || r.status == 'Awaiting Payment')
            .length;

        final pages = [
          HomeScreen(
            controller: widget.controller,
            onNavigateTab: _selectTab,
            onOpenRequestDetail: (req) => showRequestDetailSheet(context, widget.controller, req),
          ),
          ServicesScreen(
            controller: widget.controller,
            onBackToHome: () => _selectTab(0),
            onGoToRequests: () => _selectTab(2),
          ),
          RequestsScreen(
            controller: widget.controller,
            onBackToHome: () => _selectTab(0),
            onGoToRequests: () => _selectTab(2),
          ),
          ProfileScreen(controller: widget.controller),
        ];

        return Scaffold(
          body: IndexedStack(index: _tabIndex, children: pages),
          bottomNavigationBar: _KayAnlogBottomNav(
            currentIndex: _tabIndex,
            requestsBadgeCount: activeRequests,
            hasPaymentDue: awaitingPay,
            onSelect: _selectTab,
          ),
        );
      },
    );
  }
}

/// Custom Bottom Navigation Bar matching the exact Kay-Anlog Connect Figma BottomNav
/// with active filled icons and subtle Requests status indicator dot.
class _KayAnlogBottomNav extends StatelessWidget {
  const _KayAnlogBottomNav({
    required this.currentIndex,
    required this.requestsBadgeCount,
    required this.hasPaymentDue,
    required this.onSelect,
  });

  final int currentIndex;
  final int requestsBadgeCount;
  final bool hasPaymentDue;
  final void Function(int index) onSelect;

  static const _items = [
    (Icons.home_outlined, Icons.home_rounded, 'Home'),
    (Icons.description_outlined, Icons.description_rounded, 'Services'),
    (Icons.schedule_outlined, Icons.schedule_rounded, 'Requests'),
    (Icons.person_outline_rounded, Icons.person_rounded, 'Profile'),
  ];

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: const Border(top: BorderSide(color: AppColors.border, width: 1)),
        boxShadow: [
          BoxShadow(
            color: AppColors.deepForest.withValues(alpha: 0.05),
            blurRadius: 14,
            offset: const Offset(0, -3),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
          child: Row(
            children: List.generate(_items.length, (i) {
              final (outlinedIcon, filledIcon, label) = _items[i];
              final selected = i == currentIndex;
              final showBadge = i == 2 && requestsBadgeCount > 0;
              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Semantics(
                    selected: selected,
                    button: true,
                    label: showBadge ? '$label, $requestsBadgeCount active' : label,
                    child: AnimatedContainer(
                      duration: reduceMotion ? Duration.zero : AppMotion.fast,
                      curve: AppMotion.curve,
                      decoration: BoxDecoration(
                        color: selected ? AppColors.primarySoft : Colors.transparent,
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: Material(
                        color: Colors.transparent,
                        borderRadius: BorderRadius.circular(13),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(13),
                          onTap: () => onSelect(i),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(minHeight: 54),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 9),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Stack(
                                    clipBehavior: Clip.none,
                                    children: [
                                      Icon(
                                        selected ? filledIcon : outlinedIcon,
                                        size: 22,
                                        color: selected ? AppColors.primary : AppColors.muted,
                                      ),
                                      if (showBadge)
                                        Positioned(
                                          top: -2,
                                          right: -5,
                                          child: Container(
                                            width: 8,
                                            height: 8,
                                            decoration: BoxDecoration(
                                              color: hasPaymentDue ? AppColors.amber : AppColors.primary,
                                              shape: BoxShape.circle,
                                              border: Border.all(
                                                color: selected ? AppColors.primarySoft : AppColors.surface,
                                                width: 1.4,
                                              ),
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    label,
                                    style: AppText.badge.copyWith(
                                      fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                                      color: selected ? AppColors.primary : AppColors.muted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}
