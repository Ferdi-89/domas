import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';
import 'app_spacing.dart';
import 'app_typography.dart';

/// Tema Material global INISIATOR dengan aturan ketat Stitch Design System:
/// strict 0px border-radius, nol elevasi/shadow, dan border hairline 1px.
class AppTheme {
  const AppTheme._();

  static ThemeData get light {
    final colorScheme = const ColorScheme.light(
      primary: AppColors.primary,
      onPrimary: AppColors.onPrimary,
      primaryContainer: AppColors.primaryContainer,
      onPrimaryContainer: AppColors.onPrimary,
      secondary: AppColors.inkMuted,
      onSecondary: AppColors.onPrimary,
      surface: AppColors.surface,
      onSurface: AppColors.onSurface,
      onSurfaceVariant: AppColors.onSurfaceVariant,
      error: AppColors.dangerRed,
      onError: AppColors.onPrimary,
      outline: AppColors.outline,
      outlineVariant: AppColors.border,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: AppColors.surfaceLowest,
      canvasColor: AppColors.surface,
      dividerColor: AppColors.border,
      splashFactory: NoSplash.splashFactory,
      highlightColor: AppColors.surfaceContainer,
      hoverColor: AppColors.surfaceSubtle,
      textTheme: TextTheme(
        displayLarge: AppTypography.displayLg(),
        headlineLarge: AppTypography.headlineLg(),
        headlineMedium: AppTypography.headlineMd(),
        headlineSmall: AppTypography.headlineSm(),
        bodyLarge: AppTypography.bodyLg(),
        bodyMedium: AppTypography.bodyMd(),
        bodySmall: AppTypography.bodySm(),
        labelLarge: AppTypography.labelLg(),
        labelSmall: AppTypography.labelSm(),
      ),
      appBarTheme: AppBarTheme(
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: AppColors.surfaceLowest,
        foregroundColor: AppColors.primary,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: AppTypography.headlineSm(),
        shape: const Border(
          bottom: BorderSide(color: AppColors.border, width: 1),
        ),
      ),
      cardTheme: const CardThemeData(
        elevation: 0,
        margin: EdgeInsets.zero,
        color: AppColors.surfaceLowest,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: AppBorders.zeroRadius,
          side: BorderSide(color: AppColors.border, width: 1),
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: AppColors.border,
        thickness: 1,
        space: 1,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          elevation: 0,
          shadowColor: Colors.transparent,
          backgroundColor: AppColors.primary,
          foregroundColor: AppColors.onPrimary,
          minimumSize: const Size(0, AppSpacing.buttonMinHeight),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          shape: AppBorders.zeroShape,
          textStyle: AppTypography.labelLg(color: AppColors.onPrimary),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          elevation: 0,
          shadowColor: Colors.transparent,
          backgroundColor: AppColors.surfaceLowest,
          foregroundColor: AppColors.primary,
          minimumSize: const Size(0, AppSpacing.buttonMinHeight),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          side: const BorderSide(color: AppColors.border, width: 1),
          shape: AppBorders.zeroShape,
          textStyle: AppTypography.labelLg(color: AppColors.primary),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.surfaceLowest,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: 14,
        ),
        hintStyle: AppTypography.bodyMd(color: AppColors.inkMuted),
        labelStyle: AppTypography.labelSm(color: AppColors.onSurfaceVariant),
        border: const OutlineInputBorder(
          borderRadius: AppBorders.zeroRadius,
          borderSide: BorderSide(color: AppColors.border, width: 1),
        ),
        enabledBorder: const OutlineInputBorder(
          borderRadius: AppBorders.zeroRadius,
          borderSide: BorderSide(color: AppColors.border, width: 1),
        ),
        focusedBorder: const OutlineInputBorder(
          borderRadius: AppBorders.zeroRadius,
          borderSide: BorderSide(color: AppColors.primary, width: 1),
        ),
        errorBorder: const OutlineInputBorder(
          borderRadius: AppBorders.zeroRadius,
          borderSide: BorderSide(color: AppColors.dangerRed, width: 1),
        ),
        focusedErrorBorder: const OutlineInputBorder(
          borderRadius: AppBorders.zeroRadius,
          borderSide: BorderSide(color: AppColors.dangerRed, width: 1),
        ),
      ),
      dialogTheme: const DialogThemeData(
        elevation: 0,
        backgroundColor: AppColors.surfaceLowest,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: AppBorders.zeroRadius,
          side: BorderSide(color: AppColors.primary, width: 1),
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        elevation: 0,
        backgroundColor: AppColors.surfaceLowest,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: AppBorders.zeroRadius,
          side: BorderSide(color: AppColors.primary, width: 1),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        elevation: 0,
        backgroundColor: AppColors.primary,
        contentTextStyle: AppTypography.bodySm(color: AppColors.onPrimary),
        shape: AppBorders.zeroShape,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}
