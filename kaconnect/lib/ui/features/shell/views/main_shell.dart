import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../data/repositories/app_controller.dart';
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
  DateTime? _lastSyncAt;
  Timer? _syncTimer;

  static const _backgroundPollInterval = Duration(seconds: 25);
  static const _tabSwitchCooldown = Duration(seconds: 4);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _syncTimer = Timer.periodic(
      _backgroundPollInterval,
      (_) {
        // Poll only while viewing live-status tabs (Home or Requests) to save battery & data.
        if (_tabIndex == 0 || _tabIndex == 2) {
          _syncIfActive();
        }
      },
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      checkAndPromptAppUpdate(context, widget.controller);
    });
  }

  @override
  void dispose() {
    _syncTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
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
    if (index != _tabIndex) {
      HapticFeedback.selectionClick();
    }
    setState(() => _tabIndex = index);
    if (index == 0 || index == 2) {
      _syncIfActive();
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
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.border, width: 1)),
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
                  child: Material(
                    color: selected ? AppColors.primarySoft : Colors.transparent,
                    borderRadius: BorderRadius.circular(12),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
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
              );
            }),
          ),
        ),
      ),
    );
  }
}
