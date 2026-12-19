import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_colors.dart';

/// Sistem tipografi DOMAS sesuai DESIGN.md:
/// - Rubik: display & headline (angka hero, heading)
/// - Plus Jakarta Sans: title, body, label (UI, navigasi, konten)
/// - Geist Mono: nomor rekening / kode numerik ringkas
/// Semua angka menggunakan tabular-nums (`tabularFigures`).
class AppTypography {
  const AppTypography._();

  static const List<FontFeature> tabularFigures = <FontFeature>[
    FontFeature.tabularFigures(),
  ];

  static TextStyle displayLg({Color color = AppColors.onSurface}) =>
      GoogleFonts.rubik(
        fontSize: 36,
        fontWeight: FontWeight.w700,
        height: 44 / 36,
        letterSpacing: -0.75,
        color: color,
        fontFeatures: tabularFigures,
      );

  static TextStyle displayLgMobile({Color color = AppColors.onSurface}) =>
      GoogleFonts.rubik(
        fontSize: 28,
        fontWeight: FontWeight.w700,
        height: 36 / 28,
        letterSpacing: -0.5,
        color: color,
        fontFeatures: tabularFigures,
      );

  static TextStyle headlineLg({Color color = AppColors.onSurface}) =>
      GoogleFonts.rubik(
        fontSize: 28,
        fontWeight: FontWeight.w600,
        height: 36 / 28,
        letterSpacing: -0.4,
        color: color,
        fontFeatures: tabularFigures,
      );

  static TextStyle headlineLgMobile({Color color = AppColors.onSurface}) =>
      GoogleFonts.rubik(
        fontSize: 22,
        fontWeight: FontWeight.w600,
        height: 28 / 22,
        letterSpacing: -0.25,
        color: color,
        fontFeatures: tabularFigures,
      );

  static TextStyle headlineMd({Color color = AppColors.onSurface}) =>
      GoogleFonts.rubik(
        fontSize: 22,
        fontWeight: FontWeight.w600,
        height: 28 / 22,
        letterSpacing: -0.2,
        color: color,
        fontFeatures: tabularFigures,
      );

  static TextStyle headlineSm({Color color = AppColors.onSurface}) =>
      GoogleFonts.rubik(
        fontSize: 18,
        fontWeight: FontWeight.w600,
        height: 24 / 18,
        letterSpacing: -0.1,
        color: color,
        fontFeatures: tabularFigures,
      );

  static TextStyle titleLg({Color color = AppColors.onSurface}) =>
      GoogleFonts.plusJakartaSans(
        fontSize: 18,
        fontWeight: FontWeight.w600,
        height: 24 / 18,
        letterSpacing: 0,
        color: color,
        fontFeatures: tabularFigures,
      );

  static TextStyle titleMd({Color color = AppColors.onSurface}) =>
      GoogleFonts.plusJakartaSans(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        height: 22 / 16,
        letterSpacing: 0,
        color: color,
        fontFeatures: tabularFigures,
      );

  static TextStyle titleSm({Color color = AppColors.onSurface}) =>
      GoogleFonts.plusJakartaSans(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        height: 20 / 14,
        letterSpacing: 0,
        color: color,
        fontFeatures: tabularFigures,
      );

  static TextStyle bodyLg({Color color = AppColors.onSurface}) =>
      GoogleFonts.plusJakartaSans(
        fontSize: 16,
        fontWeight: FontWeight.w400,
        height: 24 / 16,
        letterSpacing: 0,
        color: color,
        fontFeatures: tabularFigures,
      );

  static TextStyle bodyMd({Color color = AppColors.onSurface}) =>
      GoogleFonts.plusJakartaSans(
        fontSize: 14,
        fontWeight: FontWeight.w400,
        height: 20 / 14,
        letterSpacing: 0,
        color: color,
        fontFeatures: tabularFigures,
      );

  static TextStyle bodySm({Color color = AppColors.onSurfaceVariant}) =>
      GoogleFonts.plusJakartaSans(
        fontSize: 12,
        fontWeight: FontWeight.w400,
        height: 16 / 12,
        letterSpacing: 0.1,
        color: color,
        fontFeatures: tabularFigures,
      );

  static TextStyle labelLg({Color color = AppColors.onSurface}) =>
      GoogleFonts.plusJakartaSans(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        height: 20 / 14,
        letterSpacing: 0.1,
        color: color,
        fontFeatures: tabularFigures,
      );

  static TextStyle labelMd({Color color = AppColors.onSurfaceVariant}) =>
      GoogleFonts.plusJakartaSans(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        height: 16 / 12,
        letterSpacing: 0.2,
        color: color,
        fontFeatures: tabularFigures,
      );

  static TextStyle labelSm({Color color = AppColors.onSurfaceVariant}) =>
      GoogleFonts.plusJakartaSans(
        fontSize: 11,
        fontWeight: FontWeight.w600,
        height: 16 / 11,
        letterSpacing: 0.3,
        color: color,
        fontFeatures: tabularFigures,
      );

  static TextStyle monoMd({Color color = AppColors.onSurfaceVariant}) =>
      GoogleFonts.geistMono(
        fontSize: 13,
        fontWeight: FontWeight.w500,
        height: 18 / 13,
        letterSpacing: 0,
        color: color,
        fontFeatures: tabularFigures,
      );
}
