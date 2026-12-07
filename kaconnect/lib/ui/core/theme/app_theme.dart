import 'package:material_ui/material_ui.dart';

/// Centralized Kay-Anlog Connect semantic color tokens (60-30-10 synced with web portal).
class AppColors {
  const AppColors._();

  // 60% Dominant Neutral Surfaces
  static const canvas = Color(0xFFF8FAF7);
  static const surface = Color(0xFFFFFFFF);
  static const surfaceMuted = Color(0xFFEDF2ED);
  static const desktopBackdrop = Color(0xFFE8EEE6);
  static const border = Color(0xFFE1E7DE);
  static const borderStrong = Color(0xFFC8D8C9);

  // 30% Secondary Brand & Structure (Deep Forest + Ink)
  static const deepForest = Color(0xFF0C302A);
  static const forest = Color(0xFF123C35);
  static const ink = Color(0xFF1E3A29);
  static const muted = Color(0xFF556658);
  static const hint = Color(0xFF637263);
  static const onDark = Color(0xFFFFFFFF);
  static const onDarkSubtle = Color(0xFFD3E6DC);
  static const onDarkMuted = Color(0xFFBED7CA);

  // 10% Primary Accent & Soft Tints
  static const primary = Color(0xFF276747);
  static const primaryDark = Color(0xFF1E5238);
  static const primarySoft = Color(0xFFEAF5EB);
  static const primaryBorder = Color(0xFFC2E2C7);

  // Semantic Accents (Status & Alerts Only)
  static const amber = Color(0xFFD98218);
  static const amberSoft = Color(0xFFFFF2D5);
  static const amberDark = Color(0xFF74500B);
  static const info = Color(0xFF285881);
  static const infoSoft = Color(0xFFE8F0FA);
  static const danger = Color(0xFFA32828);
  static const dangerSoft = Color(0xFFFDF2F2);
  static const dangerBorder = Color(0xFFEED0CE);
}

/// Shared motion tokens synced with Laravel motion.css (asymmetric exit-faster-than-enter).
class AppMotion {
  const AppMotion._();

  static const fast = Duration(milliseconds: 150);
  static const exit = Duration(milliseconds: 120);
  static const press = Duration(milliseconds: 90);
  static const standard = Duration(milliseconds: 220);

  static const curve = Cubic(0.2, 0.8, 0.2, 1.0);
  static const enterCurve = Cubic(0.22, 1.0, 0.36, 1.0);
}

/// Shared 4/8dp spacing rhythm tokens.
class AppSpacing {
  const AppSpacing._();

  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double xxl = 24;
}

/// Centralized 8-step mobile typography scale (11, 12, 13, 15, 16, 19, 22, 26)
/// with tabular numerals on metrics, badges, and key figures.
class AppText {
  const AppText._();

  static const _tabular = [FontFeature.tabularFigures()];

  static const hero = TextStyle(
    fontSize: 26,
    fontWeight: FontWeight.w800,
    color: AppColors.onDark,
    height: 1.15,
    letterSpacing: -0.45,
  );

  static const pageTitle = TextStyle(
    fontSize: 22,
    fontWeight: FontWeight.w800,
    color: AppColors.ink,
    height: 1.2,
    letterSpacing: -0.35,
  );

  static const appBar = TextStyle(
    fontSize: 19,
    fontWeight: FontWeight.w800,
    color: AppColors.ink,
    height: 1.22,
    letterSpacing: -0.3,
  );

  static const section = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w800,
    color: AppColors.ink,
    height: 1.28,
    letterSpacing: -0.2,
  );

  static const cardTitle = TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w700,
    color: AppColors.ink,
    height: 1.32,
  );

  static const metric = TextStyle(
    fontSize: 22,
    fontWeight: FontWeight.w800,
    color: AppColors.ink,
    height: 1.15,
    letterSpacing: -0.4,
    fontFeatures: _tabular,
  );

  static const body = TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w400,
    color: AppColors.ink,
    height: 1.46,
  );

  static const bodyMuted = TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w400,
    color: AppColors.muted,
    height: 1.46,
  );

  static const fieldLabel = TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w700,
    color: AppColors.ink,
  );

  static const caption = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w400,
    color: AppColors.muted,
    height: 1.4,
    fontFeatures: _tabular,
  );

  static const captionBold = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w700,
    color: AppColors.ink,
    height: 1.35,
    fontFeatures: _tabular,
  );

  static const overline = TextStyle(
    fontSize: 11,
    fontWeight: FontWeight.w800,
    color: AppColors.primary,
    letterSpacing: 0.65,
  );

  static const badge = TextStyle(
    fontSize: 11,
    fontWeight: FontWeight.w700,
    letterSpacing: 0.1,
    fontFeatures: _tabular,
  );
}

class AppTheme {
  static ThemeData build() {
    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.primary,
      primary: AppColors.primary,
      secondary: AppColors.deepForest,
      surface: AppColors.surface,
      error: AppColors.danger,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: AppColors.canvas,
      splashColor: AppColors.primary.withValues(alpha: 0.08),
      highlightColor: AppColors.primary.withValues(alpha: 0.04),
      dividerTheme: const DividerThemeData(
        color: AppColors.border,
        thickness: 1,
        space: 1,
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: AppColors.primary,
        selectionColor: AppColors.primary.withValues(alpha: 0.22),
        selectionHandleColor: AppColors.primary,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.ink,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: AppText.appBar,
      ),
      cardTheme: CardThemeData(
        color: AppColors.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: AppColors.border),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        modalBarrierColor: AppColors.deepForest.withValues(alpha: 0.48),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.surface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        hintStyle: const TextStyle(color: AppColors.hint, fontSize: 13.5),
        labelStyle: const TextStyle(color: AppColors.muted, fontSize: 13.5),
        errorStyle: const TextStyle(
          color: AppColors.danger,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.borderStrong),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.borderStrong),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.primary, width: 1.8),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.danger),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.danger, width: 1.8),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: AppColors.onDark,
          minimumSize: const Size(64, 52),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          tapTargetSize: MaterialTapTargetSize.padded,
          elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          backgroundColor: AppColors.surface,
          foregroundColor: AppColors.ink,
          minimumSize: const Size(64, 52),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          tapTargetSize: MaterialTapTargetSize.padded,
          side: const BorderSide(color: AppColors.borderStrong, width: 1.25),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          tapTargetSize: MaterialTapTargetSize.padded,
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.deepForest,
        contentTextStyle: AppText.body.copyWith(
          color: AppColors.onDark,
          fontWeight: FontWeight.w600,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        elevation: 6,
      ),
    );
  }
}
