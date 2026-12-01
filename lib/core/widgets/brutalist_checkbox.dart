import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

/// Checkbox kotak tajam 18x18px (0px radius) sesuai Stitch Design System.
class BrutalistCheckbox extends StatelessWidget {
  const BrutalistCheckbox({
    super.key,
    required this.value,
    required this.onChanged,
  });

  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onChanged == null ? null : () => onChanged!(!value),
      borderRadius: AppBorders.zeroRadius,
      child: Container(
        width: AppSpacing.checkboxSize,
        height: AppSpacing.checkboxSize,
        decoration: BoxDecoration(
          color: value ? AppColors.primary : AppColors.surfaceLowest,
          border: Border.all(
            color: AppColors.primary,
            width: AppBorders.hairlineWidth,
          ),
        ),
        alignment: Alignment.center,
        child: value
            ? const Icon(
                Icons.check,
                size: 13,
                color: AppColors.onPrimary,
              )
            : null,
      ),
    );
  }
}
