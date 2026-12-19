import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';

enum BrutalistButtonVariant { primary, secondary, danger }

/// Tombol Swiss-Brutalist dengan sudut tajam 0px, tinggi minimal 48px, dan tanpa shadow.
class BrutalistButton extends StatelessWidget {
  const BrutalistButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.variant = BrutalistButtonVariant.primary,
    this.icon,
    this.trailingTag,
    this.expand = false,
    this.isLoading = false,
    this.compact = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final BrutalistButtonVariant variant;
  final IconData? icon;
  final String? trailingTag;
  final bool expand;
  final bool isLoading;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final isDisabled = onPressed == null || isLoading;

    final Color bgColor;
    final Color fgColor;
    final Color borderColor;

    switch (variant) {
      case BrutalistButtonVariant.primary:
        bgColor = isDisabled ? AppColors.surfaceContainerHigh : AppColors.primary;
        fgColor = isDisabled ? AppColors.inkMuted : AppColors.onPrimary;
        borderColor = bgColor;
      case BrutalistButtonVariant.secondary:
        bgColor = AppColors.surfaceLowest;
        fgColor = isDisabled ? AppColors.inkMuted : AppColors.primary;
        borderColor = AppColors.border;
      case BrutalistButtonVariant.danger:
        bgColor = isDisabled ? AppColors.surfaceContainerHigh : AppColors.dangerRed;
        fgColor = isDisabled ? AppColors.inkMuted : AppColors.onPrimary;
        borderColor = bgColor;
    }

    final height = compact ? 38.0 : AppSpacing.buttonMinHeight;
    final horizontalPad = (compact || trailingTag != null)
        ? AppSpacing.md
        : AppSpacing.lg;

    final content = Row(
      mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: trailingTag != null
          ? MainAxisAlignment.spaceBetween
          : MainAxisAlignment.center,
      children: [
        Flexible(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (isLoading) ...[
                SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: fgColor,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
              ] else if (icon != null) ...[
                Icon(icon, size: 16, color: fgColor),
                const SizedBox(width: AppSpacing.sm),
              ],
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.labelLg(color: fgColor),
                ),
              ),
            ],
          ),
        ),
        if (trailingTag != null) ...[
          const SizedBox(width: AppSpacing.sm),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: variant == BrutalistButtonVariant.primary
                  ? AppColors.primaryContainer
                  : AppColors.surfaceSubtle,
              border: Border.all(color: AppColors.outline, width: 1),
            ),
            child: Text(
              trailingTag!,
              maxLines: 1,
              softWrap: false,
              style: AppTypography.labelSm(
                color: variant == BrutalistButtonVariant.primary
                    ? AppColors.outlineVariant
                    : AppColors.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ],
    );

    return Material(
      color: bgColor,
      shape: RoundedRectangleBorder(
        borderRadius: AppBorders.zeroRadius,
        side: BorderSide(color: borderColor, width: AppBorders.hairlineWidth),
      ),
      child: InkWell(
        onTap: isDisabled ? null : onPressed,
        borderRadius: AppBorders.zeroRadius,
        child: Container(
          constraints: BoxConstraints(minHeight: height),
          width: expand ? double.infinity : null,
          padding: EdgeInsets.symmetric(
            horizontal: horizontalPad,
            vertical: compact ? AppSpacing.xs : 12,
          ),
          alignment: Alignment.center,
          child: content,
        ),
      ),
    );
  }
}
