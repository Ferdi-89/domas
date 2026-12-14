import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

/// Progress bar datar 8px (0px radius) dengan pewarnaan semantik threshold budget:
/// `< 80%` (Hijau/Aman), `80% - 99%` (Amber/Waspada), `>= 100%` (Merah/Overbudget).
class BrutalistProgressBar extends StatelessWidget {
  const BrutalistProgressBar({
    super.key,
    required this.ratio,
    this.useGreenUnderThreshold = true,
  });

  /// Rasio pemakaian (mis. `0.84` untuk 84%, `1.10` untuk 110%).
  final double ratio;
  final bool useGreenUnderThreshold;

  Color get _fillColor {
    if (ratio >= 1.0) return AppColors.dangerRed;
    if (ratio >= 0.8) return AppColors.warningAmber;
    return useGreenUnderThreshold ? AppColors.safeGreen : AppColors.primary;
  }

  @override
  Widget build(BuildContext context) {
    final clamped = ratio.clamp(0.0, 1.0);
    return Container(
      height: AppSpacing.progressBarHeight,
      width: double.infinity,
      decoration: BoxDecoration(
        color: AppColors.surfaceLow,
        borderRadius: BorderRadius.circular(999),
      ),
      clipBehavior: Clip.antiAlias,
      child: FractionallySizedBox(
        alignment: Alignment.centerLeft,
        widthFactor: clamped,
        child: Container(
          decoration: BoxDecoration(
            color: _fillColor,
            borderRadius: BorderRadius.circular(999),
          ),
        ),
      ),
    );
  }
}
