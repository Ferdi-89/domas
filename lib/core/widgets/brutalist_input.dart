import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';

/// Input teks/nominal bergaya Swiss-Brutalist (0px radius, tinggi min 48px, prefix Rp opsional).
class BrutalistInput extends StatelessWidget {
  const BrutalistInput({
    super.key,
    this.controller,
    this.label,
    this.hintText,
    this.prefixText,
    this.prefixIcon,
    this.suffixWidget,
    this.obscureText = false,
    this.keyboardType,
    this.inputFormatters,
    this.validator,
    this.onChanged,
    this.maxLines = 1,
    this.enabled = true,
  });

  final TextEditingController? controller;
  final String? label;
  final String? hintText;
  final String? prefixText;
  final Widget? prefixIcon;
  final Widget? suffixWidget;
  final bool obscureText;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? inputFormatters;
  final String? Function(String?)? validator;
  final ValueChanged<String>? onChanged;
  final int maxLines;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (label != null) ...[
          Text(
            label!.toUpperCase(),
            style: AppTypography.labelSm(color: AppColors.onSurfaceVariant),
          ),
          const SizedBox(height: AppSpacing.xs),
        ],
        TextFormField(
          controller: controller,
          obscureText: obscureText,
          keyboardType: keyboardType,
          inputFormatters: inputFormatters,
          validator: validator,
          onChanged: onChanged,
          maxLines: maxLines,
          enabled: enabled,
          style: AppTypography.bodyMd(color: AppColors.primary),
          decoration: InputDecoration(
            hintText: hintText,
            prefixIcon: prefixIcon ??
                (prefixText != null
                    ? Padding(
                        padding: const EdgeInsets.only(
                          left: AppSpacing.md,
                          right: AppSpacing.sm,
                        ),
                        child: Text(
                          prefixText!,
                          style: AppTypography.bodyMd(color: AppColors.inkMuted),
                        ),
                      )
                    : null),
            prefixIconConstraints: const BoxConstraints(
              minHeight: AppSpacing.inputMinHeight,
              minWidth: 0,
            ),
            suffixIcon: suffixWidget,
          ),
        ),
      ],
    );
  }
}
