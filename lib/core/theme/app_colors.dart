import 'package:flutter/material.dart';

/// Palet warna Minimalis Modern terinspirasi Google (DOMAS Design System).
class AppColors {
  const AppColors._();

  // Canvas & Surfaces
  static const Color background = Color(0xFFF8F9FA);
  static const Color surface = Color(0xFFF8F9FA);
  static const Color surfaceLowest = Color(0xFFFFFFFF);
  static const Color surfaceLow = Color(0xFFF1F3F4);
  static const Color surfaceSubtle = Color(0xFFF1F3F4);
  static const Color surfaceContainer = Color(0xFFE8EAED);
  static const Color surfaceContainerHigh = Color(0xFFDADCE0);
  static const Color surfaceDim = Color(0xFFDADCE0);

  // Google Brand & Semantic Palette
  static const Color googleBlue = Color(0xFF4285F4);
  static const Color googleBlueDark = Color(0xFF1A73E8);
  static const Color googleBlueTint = Color(0xFFE8F0FE);
  static const Color tintBlue = googleBlueTint;
  static const Color onTintBlue = Color(0xFF174EA6);

  static const Color googleGreen = Color(0xFF34A853);
  static const Color googleGreenDark = Color(0xFF137333);
  static const Color googleGreenTint = Color(0xFFE6F4EA);
  static const Color tintGreen = googleGreenTint;
  static const Color onTintGreen = Color(0xFF137333);

  static const Color googleRed = Color(0xFFEA4335);
  static const Color googleRedDark = Color(0xFFD93025);
  static const Color googleRedTint = Color(0xFFFCE8E6);
  static const Color tintRed = googleRedTint;
  static const Color onTintRed = Color(0xFFC5221F);

  static const Color googleYellow = Color(0xFFFBBC04);
  static const Color googleYellowDark = Color(0xFFAB5E00);
  static const Color googleYellowTint = Color(0xFFFEF7E0);
  static const Color tintYellow = googleYellowTint;
  static const Color onTintYellow = Color(0xFFAB5E00);

  // Ink & Brand Hierarchy
  static const Color primary = googleBlueDark;
  static const Color pureBlack = Color(0xFF202124);
  static const Color primaryContainer = googleBlueTint;
  static const Color onPrimary = Color(0xFFFFFFFF);
  static const Color secondary = googleBlue;
  static const Color onSurface = Color(0xFF202124);
  static const Color onSurfaceVariant = Color(0xFF5F6368);
  static const Color inkMuted = Color(0xFF80868B);

  // Structural Hairline Borders
  static const Color border = Color(0xFFE8EAED);
  static const Color outlineVariant = Color(0xFFDADCE0);
  static const Color outline = Color(0xFFBDC1C6);
  static const Color borderActive = googleBlueDark;

  // Semantic Accents
  static const Color safeGreen = googleGreenDark;
  static const Color safeGreenTint = googleGreenTint;
  static const Color safeGreenContainer = googleGreenTint;

  static const Color warningAmber = googleYellowDark;
  static const Color warningAmberTint = googleYellowTint;
  static const Color warningAmberContainer = googleYellowTint;

  static const Color dangerRed = googleRedDark;
  static const Color dangerRedTint = googleRedTint;
  static const Color dangerRedContainer = googleRedTint;
  static const Color onDangerContainer = googleRedDark;
}
