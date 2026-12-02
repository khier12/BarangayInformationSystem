import 'package:material_ui/material_ui.dart';

/// Centralized Kay-Anlog Connect semantic color tokens (matches Figma variables).
class AppColors {
  const AppColors._();

  // Brand & Surfaces
  static const primary = Color(0xFF1F6E4A);
  static const primaryDark = Color(0xFF165337);
  static const deepForest = Color(0xFF0F2F28);
  static const canvas = Color(0xFFF5F8F5);
  static const surface = Color(0xFFFFFFFF);
  static const surfaceMuted = Color(0xFFECF1ED);
  static const desktopBackdrop = Color(0xFFE4ECE7);

  // Soft Tints & Borders
  static const primarySoft = Color(0xFFE8F5ED);
  static const primaryBorder = Color(0xFFB7DBC6);
  static const border = Color(0xFFDDE6DF);

  // Semantic Accents
  static const amber = Color(0xFFD98218);
  static const amberSoft = Color(0xFFFFF4E0);
  static const amberDark = Color(0xFFB4620A);
  static const info = Color(0xFF2463A8);
  static const infoSoft = Color(0xFFE9F2FC);
  static const danger = Color(0xFFC0322B);
  static const dangerSoft = Color(0xFFFDECEC);
  static const dangerBorder = Color(0xFFEDB4B1);

  // Text Colors
  static const ink = Color(0xFF15291E);
  static const muted = Color(0xFF52665A);
  static const hint = Color(0xFF7B8E83);
  static const onDark = Color(0xFFFFFFFF);
  static const onDarkSubtle = Color(0xFFD3E6DC);
  static const onDarkMuted = Color(0xFFB8D4C7);
}

/// Centralized 8-step mobile typography scale (11, 12, 13, 15, 16, 19, 22, 26).
class AppText {
  const AppText._();

  static const hero = TextStyle(
    fontSize: 26,
    fontWeight: FontWeight.w800,
    color: AppColors.onDark,
    height: 1.16,
    letterSpacing: -0.4,
  );

  static const pageTitle = TextStyle(
    fontSize: 22,
    fontWeight: FontWeight.w800,
    color: AppColors.ink,
    letterSpacing: -0.35,
  );

  static const appBar = TextStyle(
    fontSize: 19,
    fontWeight: FontWeight.w800,
    color: AppColors.ink,
    letterSpacing: -0.3,
  );

  static const section = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w800,
    color: AppColors.ink,
    letterSpacing: -0.2,
  );

  static const cardTitle = TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w700,
    color: AppColors.ink,
  );

  static const body = TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w400,
    color: AppColors.ink,
    height: 1.42,
  );

  static const bodyMuted = TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w400,
    color: AppColors.muted,
    height: 1.42,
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
    height: 1.38,
  );

  static const captionBold = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w700,
    color: AppColors.ink,
  );

  static const overline = TextStyle(
    fontSize: 11,
    fontWeight: FontWeight.w800,
    color: AppColors.primary,
    letterSpacing: 0.6,
  );

  static const badge = TextStyle(
    fontSize: 11,
    fontWeight: FontWeight.w700,
    letterSpacing: 0.1,
  );
}

class AppTheme {
  static ThemeData build() {
    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.primary,
      primary: AppColors.primary,
      secondary: AppColors.amber,
      surface: AppColors.surface,
      error: AppColors.danger,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: AppColors.canvas,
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
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: AppColors.border),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.surface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        hintStyle: const TextStyle(color: AppColors.hint, fontSize: 13),
        labelStyle: const TextStyle(color: AppColors.muted, fontSize: 13),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.primary, width: 1.8),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.danger),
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
          side: const BorderSide(color: AppColors.border, width: 1.25),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(48, 44),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          tapTargetSize: MaterialTapTargetSize.padded,
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }
}
