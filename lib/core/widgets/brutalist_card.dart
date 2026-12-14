import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

/// Kartu datar bergaya Swiss-Brutalist dengan sudut tajam 0px dan border hairline 1px.
class BrutalistCard extends StatelessWidget {
  const BrutalistCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppSpacing.md),
    this.backgroundColor = AppColors.surfaceLowest,
    this.borderColor = AppColors.border,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color backgroundColor;
  final Color borderColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final container = Container(
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: AppBorders.cardRadius,
        border: Border.all(
          color: borderColor,
          width: AppBorders.hairlineWidth,
        ),
      ),
      padding: padding,
      child: child,
    );

    if (onTap == null) return container;

    return InkWell(
      onTap: onTap,
      borderRadius: AppBorders.cardRadius,
      child: container,
    );
  }
}
