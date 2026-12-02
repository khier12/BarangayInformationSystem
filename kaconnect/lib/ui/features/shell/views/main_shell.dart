import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../data/repositories/app_controller.dart';
import '../../../core/theme/app_theme.dart';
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

class _MainShellState extends State<MainShell> {
  int _tabIndex = 0;

  void _selectTab(int index) {
    if (index != _tabIndex) {
      HapticFeedback.selectionClick();
    }
    setState(() => _tabIndex = index);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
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
            onSelect: _selectTab,
          ),
        );
      },
    );
  }
}

/// Custom Bottom Navigation Bar matching the exact Kay-Anlog Connect Figma BottomNav
/// (full rounded #E8F5ED active card wrapping both icon and emerald label).
class _KayAnlogBottomNav extends StatelessWidget {
  const _KayAnlogBottomNav({
    required this.currentIndex,
    required this.onSelect,
  });

  final int currentIndex;
  final void Function(int index) onSelect;

  static const _items = [
    (Icons.home_outlined, 'Home'),
    (Icons.description_outlined, 'Services'),
    (Icons.schedule_outlined, 'Requests'),
    (Icons.person_outline_rounded, 'Profile'),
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
              final (icon, label) = _items[i];
              final selected = i == currentIndex;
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
                              Icon(
                                icon,
                                size: 22,
                                color: selected ? AppColors.primary : const Color(0xFF6B7F74),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                label,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                                  color: selected ? AppColors.primary : const Color(0xFF6B7F74),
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
