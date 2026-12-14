import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_typography.dart';

enum BrutalistBadgeTone { neutral, solid, safe, warning, danger }

/// Badge/tag persegi tajam (0px radius) dengan teks satu baris agar tidak pernah terpotong.
class BrutalistBadge extends StatelessWidget {
  const BrutalistBadge({
    super.key,
    required this.label,
    this.tone = BrutalistBadgeTone.neutral,
    this.compact = false,
  });

  final String label;
  final BrutalistBadgeTone tone;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final Color bg;
    final Color border;
    final Color text;

    switch (tone) {
      case BrutalistBadgeTone.neutral:
        bg = AppColors.surfaceContainer;
        border = AppColors.border;
        text = AppColors.onSurfaceVariant;
      case BrutalistBadgeTone.solid:
        bg = AppColors.primary;
        border = AppColors.primary;
        text = AppColors.onPrimary;
      case BrutalistBadgeTone.safe:
        bg = AppColors.safeGreenTint;
        border = AppColors.safeGreen;
        text = AppColors.safeGreen;
      case BrutalistBadgeTone.warning:
        bg = AppColors.warningAmberTint;
        border = AppColors.warningAmber;
        text = AppColors.warningAmber;
      case BrutalistBadgeTone.danger:
        bg = AppColors.dangerRedTint;
        border = AppColors.dangerRed;
        text = AppColors.dangerRed;
    }

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 8 : 12,
        vertical: compact ? 3 : 6,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: border.withValues(alpha: 0.3), width: 1),
      ),
      child: Text(
        label,
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.ellipsis,
        style: AppTypography.labelSm(color: text).copyWith(
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
