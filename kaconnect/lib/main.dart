import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'data/repositories/app_controller.dart';
import 'ui/core/theme/app_theme.dart';
import 'ui/features/auth/views/login_screen.dart';
import 'ui/features/auth/views/verify_resident_screen.dart';
import 'ui/features/shell/views/main_shell.dart';
import 'ui/features/splash/views/splash_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const KayAnlogConnectApp());
}

class KayAnlogConnectApp extends StatefulWidget {
  const KayAnlogConnectApp({
    super.key,
    this.controller,
    this.minimumSplashDuration = const Duration(milliseconds: 1400),
  });

  final AppController? controller;
  final Duration minimumSplashDuration;

  @override
  State<KayAnlogConnectApp> createState() => _KayAnlogConnectAppState();
}

class _KayAnlogConnectAppState extends State<KayAnlogConnectApp> {
  late final AppController _controller;
  late final bool _ownsController;
  Timer? _splashTimer;
  bool _splashElapsed = false;

  @override
  void initState() {
    super.initState();
    _ownsController = widget.controller == null;
    _controller = widget.controller ?? AppController();
    _controller.initialize();

    if (widget.minimumSplashDuration <= Duration.zero) {
      _splashElapsed = true;
    } else {
      _splashTimer = Timer(widget.minimumSplashDuration, () {
        if (mounted) {
          setState(() => _splashElapsed = true);
        }
      });
    }
  }

  @override
  void dispose() {
    _splashTimer?.cancel();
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
          final Widget target;
          if (_controller.isInitializing || !_splashElapsed) {
            target = const SplashScreen(key: ValueKey('splash'));
          } else if (!_controller.isAuthenticated) {
            target = LoginScreen(key: const ValueKey('login'), controller: _controller);
          } else if (!_controller.isVerifiedResident) {
            target = VerifyResidentScreen(key: const ValueKey('verify'), controller: _controller);
          } else {
            target = MainShell(key: const ValueKey('shell'), controller: _controller);
          }

          return AnimatedSwitcher(
            duration: const Duration(milliseconds: 320),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            child: target,
          );
        },
      ),
    );
  }
}
