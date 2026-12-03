import 'package:material_ui/material_ui.dart';

import 'data/repositories/app_controller.dart';
import 'ui/core/theme/app_theme.dart';
import 'ui/core/widgets/common_widgets.dart';
import 'ui/features/auth/views/login_screen.dart';
import 'ui/features/auth/views/verify_resident_screen.dart';
import 'ui/features/shell/views/main_shell.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const KayAnlogConnectApp());
}

class KayAnlogConnectApp extends StatefulWidget {
  const KayAnlogConnectApp({super.key, this.controller});

  final AppController? controller;

  @override
  State<KayAnlogConnectApp> createState() => _KayAnlogConnectAppState();
}

class _KayAnlogConnectAppState extends State<KayAnlogConnectApp> {
  late final AppController _controller;
  late final bool _ownsController;

  @override
  void initState() {
    super.initState();
    _ownsController = widget.controller == null;
    _controller = widget.controller ?? AppController();
    _controller.initialize();
  }

  @override
  void dispose() {
    if (_ownsController) {
      _controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Kay-Anlog Connect',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.build(),
      builder: (context, child) {
        // Keep crisp mobile ergonomics on phones, and frame cleanly on desktop/web previews.
        return LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth > 540) {
              return Container(
                color: AppColors.desktopBackdrop,
                alignment: Alignment.center,
                child: Container(
                  width: 420,
                  margin: const EdgeInsets.symmetric(vertical: 16),
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: AppColors.canvas,
                    borderRadius: BorderRadius.circular(28),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.deepForest.withValues(alpha: 0.18),
                        blurRadius: 32,
                        offset: const Offset(0, 12),
                      ),
                    ],
                  ),
                  child: child,
                ),
              );
            }
            return child ?? const SizedBox.shrink();
          },
        );
      },
      home: ListenableBuilder(
        listenable: _controller,
        builder: (context, _) {
          if (_controller.isInitializing) {
            return Scaffold(
              backgroundColor: AppColors.deepForest,
              body: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const BrandSeal(size: 80),
                    const SizedBox(height: 16),
                    Text(
                      'Kay-Anlog Connect',
                      style: AppText.pageTitle.copyWith(color: AppColors.onDark),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Barangay Kay-Anlog · Calamba City',
                      style: AppText.body.copyWith(color: AppColors.onDarkMuted),
                    ),
                    const SizedBox(height: 22),
                    const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(strokeWidth: 2.4, color: AppColors.primarySoft),
                    ),
                  ],
                ),
              ),
            );
          }

          if (!_controller.isAuthenticated) {
            return LoginScreen(controller: _controller);
          }

          if (!_controller.isVerifiedResident) {
            return VerifyResidentScreen(controller: _controller);
          }

          return MainShell(controller: _controller);
        },
      ),
    );
  }
}
