import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_colors.dart';

/// Sistem tipografi INISIATOR: Space Grotesk (headline & hero currency) +
/// JetBrains Mono (UI, tabel, struk, metadata) dengan tabular-nums.
class AppTypography {
  const AppTypography._();

  static const List<FontFeature> tabularFigures = <FontFeature>[
    FontFeature.tabularFigures(),
  ];

  static TextStyle displayLg({Color color = AppColors.primary}) =>
      GoogleFonts.spaceGrotesk(
        fontSize: 36,
        fontWeight: FontWeight.w700,
        height: 40 / 36,
        letterSpacing: -0.72,
        color: color,
        fontFeatures: tabularFigures,
      );

  static TextStyle displayLgMobile({Color color = AppColors.primary}) =>
      GoogleFonts.spaceGrotesk(
        fontSize: 28,
        fontWeight: FontWeight.w700,
        height: 32 / 28,
        letterSpacing: -0.56,
        color: color,
        fontFeatures: tabularFigures,
      );

  static TextStyle headlineLg({Color color = AppColors.primary}) =>
      GoogleFonts.spaceGrotesk(
        fontSize: 24,
        fontWeight: FontWeight.w600,
        height: 32 / 24,
        letterSpacing: -0.24,
        color: color,
        fontFeatures: tabularFigures,
      );

  static TextStyle headlineMd({Color color = AppColors.primary}) =>
      GoogleFonts.spaceGrotesk(
        fontSize: 20,
        fontWeight: FontWeight.w600,
        height: 28 / 20,
        color: color,
        fontFeatures: tabularFigures,
      );

  static TextStyle headlineSm({Color color = AppColors.primary}) =>
      GoogleFonts.spaceGrotesk(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        height: 24 / 16,
        color: color,
        fontFeatures: tabularFigures,
      );

  static TextStyle bodyLg({Color color = AppColors.onSurface}) =>
      GoogleFonts.jetBrainsMono(
        fontSize: 15,
        fontWeight: FontWeight.w400,
        height: 22 / 15,
        color: color,
        fontFeatures: tabularFigures,
      );

  static TextStyle bodyMd({Color color = AppColors.onSurface}) =>
      GoogleFonts.jetBrainsMono(
        fontSize: 13,
        fontWeight: FontWeight.w400,
        height: 20 / 13,
        color: color,
        fontFeatures: tabularFigures,
      );

  static TextStyle bodySm({Color color = AppColors.onSurfaceVariant}) =>
      GoogleFonts.jetBrainsMono(
        fontSize: 12,
        fontWeight: FontWeight.w400,
        height: 18 / 12,
        color: color,
        fontFeatures: tabularFigures,
      );

  static TextStyle labelLg({Color color = AppColors.primary}) =>
      GoogleFonts.jetBrainsMono(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        height: 16 / 13,
        letterSpacing: 0.26,
        color: color,
        fontFeatures: tabularFigures,
      );

  static TextStyle labelSm({Color color = AppColors.inkMuted}) =>
      GoogleFonts.jetBrainsMono(
        fontSize: 11,
        fontWeight: FontWeight.w500,
        height: 14 / 11,
        letterSpacing: 0.44,
        color: color,
        fontFeatures: tabularFigures,
      );
}
