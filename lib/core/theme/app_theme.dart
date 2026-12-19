import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_colors.dart';
import 'app_spacing.dart';
import 'app_typography.dart';

/// Tema Material global DOMAS dengan gaya Minimalis Modern:
/// rounded 16px untuk kartu, 12px untuk kontrol, surface bersih, dan border #E8EAED.
class AppTheme {
  const AppTheme._();

  static ThemeData get light {
    final buttonLabelStyle = GoogleFonts.plusJakartaSans(
      fontSize: 14,
      fontWeight: FontWeight.w600,
      height: 20 / 14,
      letterSpacing: 0.1,
      fontFeatures: AppTypography.tabularFigures,
    );

    const colorScheme = ColorScheme.light(
      primary: AppColors.primary,
      onPrimary: AppColors.onPrimary,
      primaryContainer: AppColors.primaryContainer,
      onPrimaryContainer: AppColors.onTintBlue,
      secondary: AppColors.googleGreenDark,
      onSecondary: AppColors.onPrimary,
      surface: AppColors.surface,
      onSurface: AppColors.onSurface,
      onSurfaceVariant: AppColors.onSurfaceVariant,
      error: AppColors.dangerRed,
      onError: AppColors.onPrimary,
      outline: AppColors.outlineVariant,
      outlineVariant: AppColors.border,
    );

    final baseTextTheme = TextTheme(
      displayLarge: AppTypography.displayLg(),
      headlineLarge: AppTypography.headlineLg(),
      headlineMedium: AppTypography.headlineMd(),
      headlineSmall: AppTypography.headlineSm(),
      titleLarge: AppTypography.titleLg(),
      titleMedium: AppTypography.titleMd(),
      titleSmall: AppTypography.titleSm(),
      bodyLarge: AppTypography.bodyLg(),
      bodyMedium: AppTypography.bodyMd(),
      bodySmall: AppTypography.bodySm(),
      labelLarge: AppTypography.labelLg(),
      labelMedium: AppTypography.labelMd(),
      labelSmall: AppTypography.labelSm(),
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: AppColors.background,
      canvasColor: AppColors.surface,
      dividerColor: AppColors.border,
      splashFactory: NoSplash.splashFactory,
      highlightColor: AppColors.surfaceSubtle,
      hoverColor: AppColors.surfaceSubtle,
      textTheme: baseTextTheme,
      appBarTheme: AppBarTheme(
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: AppColors.surfaceLowest,
        foregroundColor: AppColors.onSurface,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: AppTypography.titleLg(),
        shape: const Border(
          bottom: BorderSide(color: AppColors.border, width: 1),
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        margin: EdgeInsets.zero,
        color: AppColors.surfaceLowest,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: AppBorders.cardRadius,
          side: const BorderSide(color: AppColors.border, width: 1),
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
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          shape: AppBorders.controlShape,
          textStyle: buttonLabelStyle,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          elevation: 0,
          shadowColor: Colors.transparent,
          backgroundColor: AppColors.primary,
          foregroundColor: AppColors.onPrimary,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          shape: AppBorders.controlShape,
          textStyle: buttonLabelStyle,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          elevation: 0,
          shadowColor: Colors.transparent,
          backgroundColor: AppColors.surfaceLowest,
          foregroundColor: AppColors.onSurface,
          minimumSize: const Size(0, AppSpacing.buttonMinHeight),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          side: const BorderSide(color: AppColors.border, width: 1),
          shape: AppBorders.controlShape,
          textStyle: buttonLabelStyle,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.surfaceLowest,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: 12,
        ),
        hintStyle: AppTypography.bodyMd(color: AppColors.onSurfaceVariant),
        labelStyle: AppTypography.labelMd(color: AppColors.onSurfaceVariant),
        border: OutlineInputBorder(
          borderRadius: AppBorders.controlRadius,
          borderSide: const BorderSide(color: AppColors.border, width: 1),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: AppBorders.controlRadius,
          borderSide: const BorderSide(color: AppColors.border, width: 1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: AppBorders.controlRadius,
          borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: AppBorders.controlRadius,
          borderSide: const BorderSide(color: AppColors.dangerRed, width: 1),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: AppBorders.controlRadius,
          borderSide: const BorderSide(color: AppColors.dangerRed, width: 1.5),
        ),
      ),
      dialogTheme: DialogThemeData(
        elevation: 0,
        backgroundColor: AppColors.surfaceLowest,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: AppBorders.cardRadius,
          side: const BorderSide(color: AppColors.border, width: 1),
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        elevation: 0,
        backgroundColor: AppColors.surfaceLowest,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
          side: BorderSide(color: AppColors.border, width: 1),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        elevation: 0,
        backgroundColor: AppColors.onSurface,
        contentTextStyle: AppTypography.bodySm(color: AppColors.onPrimary),
        shape: AppBorders.controlShape,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}
