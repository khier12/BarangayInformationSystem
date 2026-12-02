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
            onGoToRequests: () => _selectTab(2),
          ),
          RequestsScreen(
            controller: widget.controller,
            onGoToRequests: () => _selectTab(2),
          ),
          ProfileScreen(controller: widget.controller),
        ];

        return Scaffold(
          body: IndexedStack(index: _tabIndex, children: pages),
          bottomNavigationBar: Container(
            decoration: const BoxDecoration(
              color: AppColors.surface,
              border: Border(top: BorderSide(color: AppColors.border)),
            ),
            child: NavigationBar(
              selectedIndex: _tabIndex,
              onDestinationSelected: _selectTab,
              backgroundColor: AppColors.surface,
              indicatorColor: AppColors.primarySoft,
              height: 68,
              labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
              destinations: const [
                NavigationDestination(
                  icon: Icon(Icons.home_outlined, color: AppColors.muted),
                  selectedIcon: Icon(Icons.home_rounded, color: AppColors.primary),
                  label: 'Home',
                ),
                NavigationDestination(
                  icon: Icon(Icons.description_outlined, color: AppColors.muted),
                  selectedIcon: Icon(Icons.description_rounded, color: AppColors.primary),
                  label: 'Services',
                ),
                NavigationDestination(
                  icon: Icon(Icons.schedule_outlined, color: AppColors.muted),
                  selectedIcon: Icon(Icons.schedule_rounded, color: AppColors.primary),
                  label: 'Requests',
                ),
                NavigationDestination(
                  icon: Icon(Icons.person_outline_rounded, color: AppColors.muted),
                  selectedIcon: Icon(Icons.person_rounded, color: AppColors.primary),
                  label: 'Profile',
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
